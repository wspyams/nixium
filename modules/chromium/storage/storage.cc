// Sets values in the storage of an extension while the browser is closed:
//
//   nixium-storage <database> <backup> < changes.json
//
//   {
//     "previous": {"options": {"autoUpdate": 7}},
//     "declared": {"theme": {"mode": "dark"}}
//   }
//
// The database changes completely or not at all. The backup is its state before the first change

#include <fcntl.h>
#include <leveldb/db.h>
#include <leveldb/env.h>
#include <leveldb/write_batch.h>
#include <stdio.h>
#include <sys/stat.h>
#include <unistd.h>

#include <filesystem>
#include <iostream>
#include <map>
#include <memory>
#include <nlohmann/json.hpp>
#include <set>
#include <string>
#include <system_error>

namespace fs = std::filesystem;
using nlohmann::json;
using Data = std::map<std::string, std::string>;

void check(const leveldb::Status& status) {
  if (!status.ok()) throw std::runtime_error(status.ToString());
}

void check(int result, const fs::path& path) {
  if (result < 0) throw std::system_error(errno, std::generic_category(), path);
}

void lock(const fs::path& path) {
  leveldb::FileLock* held;
  check(leveldb::Env::Default()->LockFile(path, &held));
}

std::unique_ptr<leveldb::DB> open(const fs::path& path, bool create) {
  leveldb::Options options;
  options.create_if_missing = create;
  options.paranoid_checks = true;
  leveldb::DB* db;
  check(leveldb::DB::Open(options, path, &db));
  return std::unique_ptr<leveldb::DB>(db);
}

Data read(leveldb::DB& db) {
  leveldb::ReadOptions options;
  options.verify_checksums = true;
  std::unique_ptr<leveldb::Iterator> entry(db.NewIterator(options));
  Data data;
  for (entry->SeekToFirst(); entry->Valid(); entry->Next())
    data[entry->key().ToString()] = entry->value().ToString();
  check(entry->status());
  return data;
}

bool sameKind(const json& a, const json& b) {
  return a.is_object() == b.is_object() && a.is_array() == b.is_array();
}

// Removes what is no longer declared, or declared as another kind, if it still is as it was set.
// Everything else came from the user or the extension
void removeStale(json& value, const json& previous, const json& declared) {
  if (!value.is_object()) return;
  for (const auto& [key, was] : previous.items()) {
    if (!value.contains(key)) continue;
    const bool stays = declared.contains(key) && sameKind(was, declared[key]);
    if (was.is_object() && !was.empty())
      removeStale(value[key], was, stays ? declared[key] : json::object());
    else if (!stays && value[key] == was)
      value.erase(key);
  }
}

void merge(json& value, const json& declared, const std::string& name) {
  // An extension can keep all its settings in one string, or turn a value into a list or an object
  if (!sameKind(value, declared) && !value.empty())
    throw std::runtime_error(name + ": is " + value.type_name() + ", declared as " +
                             declared.type_name());
  if (!declared.is_object()) {
    value = declared;
    return;
  }
  if (!value.is_object()) value = json::object();
  for (const auto& [key, inner] : declared.items()) merge(value[key], inner, name + "/" + key);
}

Data changed(const Data& data, const json& changes) {
  std::set<std::string> keys;
  for (const auto& [key, _] : changes.at("previous").items()) keys.insert(key);
  for (const auto& [key, _] : changes.at("declared").items()) keys.insert(key);

  json before = json::object();
  for (const auto& key : keys)
    if (data.contains(key)) before[key] = json::parse(data.at(key));

  json after = before;
  removeStale(after, changes.at("previous"), changes.at("declared"));
  merge(after, changes.at("declared"), "");

  Data result = data;
  for (const auto& key : keys) {
    if (!after.contains(key))
      result.erase(key);
    else if (!before.contains(key) || before[key] != after[key])
      result[key] = after[key].dump();
  }
  return result;
}

void copyDatabase(const fs::path& from, const fs::path& to) {
  fs::remove_all(to);
  fs::create_directories(to);
  for (const auto& entry : fs::directory_iterator(from)) {
    // Closing any descriptor of a locked file would drop the lock
    if (entry.path().filename() != "LOCK")
      fs::copy(entry, to / entry.path().filename(), fs::copy_options::recursive);
  }
  fs::permissions(to, fs::status(from).permissions());
}

void flush(const fs::path& path) {
  int file = ::open(path.c_str(), O_RDONLY);
  check(file, path);
  check(fsync(file), path);
  close(file);
}

void flushAll(const fs::path& directory) {
  for (const auto& entry : fs::recursive_directory_iterator(directory)) flush(entry);
  flush(directory);
}

void exchange(const fs::path& a, const fs::path& b) {
#ifdef __APPLE__
  check(renamex_np(a.c_str(), b.c_str(), RENAME_SWAP), b);
#else
  check(renameat2(AT_FDCWD, a.c_str(), AT_FDCWD, b.c_str(), RENAME_EXCHANGE), b);
#endif
}

// After an exchange, the work directory holds the original until the exchange is on disk
void discardOriginal(const fs::path& database, const fs::path& work) {
  if (!fs::exists(work)) return;
  flush(database.parent_path());
  flush(work.parent_path());
  fs::remove_all(work);
}

void apply(const fs::path& database, const fs::path& backup, const fs::path& work, bool exists,
           const json& changes) {
  // Even opening a database writes to it
  if (exists) copyDatabase(database, work);

  auto db = open(work, !exists);
  const Data before = read(*db);
  const Data after = changed(before, changes);
  if (after == before) {
    fs::remove_all(work);
    return;
  }

  leveldb::WriteBatch batch;
  for (const auto& [key, _] : before)
    if (!after.contains(key)) batch.Delete(key);
  for (const auto& [key, value] : after)
    if (!before.contains(key) || before.at(key) != value) batch.Put(key, value);
  check(db->Write({}, &batch));

  db.reset();
  db = open(work, false);
  if (read(*db) != after) throw std::runtime_error("the written data differs");
  db.reset();
  flushAll(work);

  if (!exists) {
    fs::create_directories(database.parent_path());
    fs::rename(work, database);
    return;
  }
  if (!fs::exists(backup)) {
    const fs::path partial = work.string() + ".backup";
    copyDatabase(database, partial);
    flushAll(partial);
    fs::rename(partial, backup);
    flush(backup.parent_path());
  }
  exchange(work, database);
}

int main(int argc, char** argv) {
  if (argc != 3) {
    std::cerr << "usage: nixium-storage <database> <backup> < changes.json\n";
    return 2;
  }
  fs::path database = argv[1];
  const fs::path backup = argv[2];
  const fs::path work = backup.string() + ".new";
  try {
    const json changes = json::parse(std::cin);
    // An exchange would replace a link instead of what it points to
    database = fs::weakly_canonical(database);
    const bool exists = fs::exists(database) && !fs::is_empty(database);
    if (!exists && changes.at("declared").empty()) return 0;

    umask(077);
    fs::create_directories(backup.parent_path());
    // Another instance would use the same work directory
    lock(backup.string() + ".lock");
    // The browser holds this one for every database that it has opened
    if (exists) {
      lock(database / "LOCK");
      discardOriginal(database, work);
    } else {
      fs::remove_all(work);
    }

    try {
      apply(database, backup, work, exists, changes);
    } catch (...) {
      std::error_code ignored;
      fs::remove_all(work, ignored);
      fs::remove_all(work.string() + ".backup", ignored);
      throw;
    }
    try {
      discardOriginal(database, work);
    } catch (const std::exception& error) {
      std::cerr << database.string() << ": " << error.what() << "\n";
    }
  } catch (const std::exception& error) {
    std::cerr << database.string() << ": " << error.what() << "\n";
    return 1;
  }
}
