#pragma once

#include <fcntl.h>
#include <leveldb/comparator.h>
#include <leveldb/db.h>
#include <leveldb/env.h>
#include <leveldb/write_batch.h>
#include <stdio.h>
#include <sys/stat.h>
#include <unistd.h>

#include <chrono>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <map>
#include <memory>
#include <nlohmann/json.hpp>
#include <optional>
#include <string>
#include <system_error>

namespace fs = std::filesystem;
using nlohmann::json;
using Data = std::map<std::string, std::string>;

// Gives the data that a database should have. What it writes to `kNotes` in the work directory goes
// into place together with the data
using Change = Data(const Data& data, const json& changes, const fs::path& database,
                    const fs::path& work);
inline const char kNotes[] = "nixium.json";

inline void check(const leveldb::Status& status) {
  if (!status.ok()) throw std::runtime_error(status.ToString());
}

inline void check(int result, const fs::path& path) {
  if (result < 0) throw std::system_error(errno, std::generic_category(), path);
}

inline void lock(const fs::path& path) {
  leveldb::FileLock* held;
  check(leveldb::Env::Default()->LockFile(path, &held));
}

// LevelDB flushes its files each time that it opens a database, which takes most of a start of the
// browser. Here it only opens copies, and `flushAll` does that for those that are kept
class Unflushed : public leveldb::EnvWrapper {
  struct File : leveldb::WritableFile {
    std::unique_ptr<leveldb::WritableFile> file;
    leveldb::Status Append(const leveldb::Slice& data) override { return file->Append(data); }
    leveldb::Status Close() override { return file->Close(); }
    leveldb::Status Flush() override { return file->Flush(); }
    leveldb::Status Sync() override { return file->Flush(); }
  };

  static leveldb::Status wrap(const leveldb::Status& status, leveldb::WritableFile** result) {
    if (!status.ok()) return status;
    auto file = std::make_unique<File>();
    file->file.reset(*result);
    *result = file.release();
    return status;
  }

 public:
  Unflushed() : EnvWrapper(leveldb::Env::Default()) {}
  leveldb::Status NewWritableFile(const std::string& path,
                                  leveldb::WritableFile** result) override {
    return wrap(target()->NewWritableFile(path, result), result);
  }
  leveldb::Status NewAppendableFile(const std::string& path,
                                    leveldb::WritableFile** result) override {
    return wrap(target()->NewAppendableFile(path, result), result);
  }
};

inline std::unique_ptr<leveldb::DB> open(const fs::path& path, bool create,
                                         const leveldb::Comparator* comparator) {
  static Unflushed environment;
  leveldb::Options options;
  options.env = &environment;
  options.comparator = comparator;
  options.create_if_missing = create;
  options.paranoid_checks = true;
  leveldb::DB* db;
  check(leveldb::DB::Open(options, path, &db));
  return std::unique_ptr<leveldb::DB>(db);
}

inline Data read(leveldb::DB& db) {
  leveldb::ReadOptions options;
  options.verify_checksums = true;
  std::unique_ptr<leveldb::Iterator> entry(db.NewIterator(options));
  Data data;
  for (entry->SeekToFirst(); entry->Valid(); entry->Next())
    data[entry->key().ToString()] = entry->value().ToString();
  check(entry->status());
  return data;
}

inline std::string contents(const fs::path& path) {
  std::ifstream file(path);
  return {std::istreambuf_iterator<char>(file), {}};
}

template <typename Json>
bool sameKind(const Json& a, const json& b) {
  return a.is_object() == b.is_object() && a.is_array() == b.is_array();
}

// Changes with every new database at the same path: the browser does not delete the notes with it
inline int64_t identityOf(const fs::path& database) {
  const auto time = fs::last_write_time(database / "LOCK");
  return std::chrono::file_clock::to_sys(time).time_since_epoch().count();
}

inline bool belongTo(const json& notes, const fs::path& database) {
  return notes.is_object() && notes.value("identity", json()) == identityOf(database);
}

inline bool isSecret(const json& value) { return value.is_object() && value.contains("_secret"); }

inline std::optional<std::string> readSecret(const fs::path& path) {
  std::error_code ignored;
  // Reading a pipe would not end
  if (!fs::is_regular_file(path, ignored)) return {};
  std::string text = contents(path);
  if (text.ends_with('\n')) text.pop_back();
  try {
    json(text).dump();
  } catch (const json::exception&) {
    return {};
  }
  if (text.empty()) return {};
  return text;
}

// Removes what is no longer declared, or declared as another kind, if it still is as it was set.
// Everything else came from the user or the extension
template <typename Json>
void removeStale(Json& value, const json& previous, const json& declared) {
  if (!value.is_object()) return;
  for (const auto& [key, was] : previous.items()) {
    if (!value.contains(key)) continue;
    if (isSecret(was)) continue;
    const bool stays = declared.contains(key) && sameKind(was, declared[key]);
    if (was.is_object() && !was.empty())
      removeStale(value[key], was, stays ? declared[key] : json::object());
    else if (!stays && json(value[key]) == was)
      value.erase(key);
  }
}

template <typename Json>
json ownPart(const Json& value, const json& previous, const json& declared) {
  json result = json::object();
  for (const auto& [name, inner] : declared.items()) {
    if (isSecret(inner)) continue;
    const Json current = value.value(name, Json());
    const json was = previous.value(name, json());
    if (inner.is_object() && !inner.empty()) {
      const json part = ownPart(current.is_object() ? current : Json::object(),
                                was.is_object() ? was : json::object(), inner);
      if (!part.empty()) result[name] = part;
    } else if (!value.contains(name) || json(current) != inner ||
               (previous.contains(name) && was == inner)) {
      result[name] = inner;
    }
  }
  return result;
}

template <typename Json>
void merge(Json& value, const json& declared, const std::string& name) {
  // An extension can keep all its settings in one string, or turn a value into a list or an object
  if (!sameKind(value, declared) && !value.empty())
    throw std::runtime_error(name + ": is " + value.type_name() + ", declared as " +
                             declared.type_name());
  if (!declared.is_object()) {
    value = declared;
    return;
  }
  if (!value.is_object()) value = Json::object();
  for (const auto& [key, inner] : declared.items()) merge(value[key], inner, name + "/" + key);
}

inline void copyDatabase(const fs::path& from, const fs::path& to) {
  fs::remove_all(to);
  fs::create_directories(to);
  for (const auto& entry : fs::directory_iterator(from)) {
    // Closing any descriptor of a locked file would drop the lock
    if (entry.path().filename() != "LOCK")
      fs::copy(entry, to / entry.path().filename(), fs::copy_options::recursive);
  }
  fs::permissions(to, fs::status(from).permissions());
}

inline void flush(const fs::path& path) {
  int file = ::open(path.c_str(), O_RDONLY);
  check(file, path);
#ifdef __APPLE__
  // There, `fsync` leaves the data in the cache of the disk. Not every file system has the other
  if (fcntl(file, F_FULLFSYNC) < 0)
#endif
    check(fsync(file), path);
  close(file);
}

inline void flushAll(const fs::path& directory) {
  for (const auto& entry : fs::recursive_directory_iterator(directory)) flush(entry);
  flush(directory);
}

inline void exchange(const fs::path& a, const fs::path& b) {
#ifdef __APPLE__
  check(renamex_np(a.c_str(), b.c_str(), RENAME_SWAP), b);
#else
  check(renameat2(AT_FDCWD, a.c_str(), AT_FDCWD, b.c_str(), RENAME_EXCHANGE), b);
#endif
}

// After an exchange, the work directory holds the original until the exchange is on disk
inline void discardOriginal(const fs::path& database, const fs::path& work) {
  if (!fs::exists(work)) return;
  flush(database.parent_path());
  flush(work.parent_path());
  fs::remove_all(work);
}

inline void apply(const fs::path& database, const fs::path& backup, const fs::path& work,
                  bool exists, const json& changes, const leveldb::Comparator* comparator,
                  Change* change) {
  // Even opening a database writes to it
  if (exists) copyDatabase(database, work);

  auto db = open(work, !exists, comparator);
  const Data before = read(*db);
  const std::string notes = contents(work / kNotes);
  const Data after = change(before, changes, database, work);
  if (after == before && contents(work / kNotes) == notes) {
    // Its background thread can still create files
    db.reset();
    fs::remove_all(work);
    return;
  }

  leveldb::WriteBatch batch;
  for (const auto& [key, _] : before)
    if (!after.contains(key)) batch.Delete(key);
  for (const auto& [key, value] : after)
    if (!before.contains(key) || before.at(key) != value) batch.Put(key, value);
  check(db->Write({}, &batch));
  const json known = json::parse(notes, nullptr, false);
  const bool hadSecret = belongTo(known, database) && known.contains("secrets") &&
                         !known["secrets"].empty();
  // Until then, the files still have what was replaced
  if (hadSecret) db->CompactRange(nullptr, nullptr);

  db.reset();
  db = open(work, false, comparator);
  if (read(*db) != after) throw std::runtime_error("the written data differs");
  db.reset();
  flushAll(work);

  if (!exists) {
    fs::create_directories(database.parent_path());
    fs::rename(work, database);
    return;
  }
  // Without a backup, a database that had secrets was created here
  if (!fs::exists(backup) && !hadSecret) {
    const fs::path partial = work.string() + ".backup";
    copyDatabase(database, partial);
    flushAll(partial);
    fs::rename(partial, backup);
    flush(backup.parent_path());
  }
  exchange(work, database);
}

inline int run(int argc, char** argv, const leveldb::Comparator* comparator, Change* change) {
  if (argc != 3) {
    std::cerr << "usage: " << fs::path(argv[0]).filename().string()
              << " <database> <backup> < changes.json\n";
    return 2;
  }
  fs::path database = argv[1];
  const fs::path backup = argv[2];
  const fs::path work = backup.string() + ".new";
  try {
    const json changes = json::parse(std::cin);
    // An exchange would replace a link instead of what it points to
    database = fs::weakly_canonical(database);
    // The browser leaves this when it deletes the rest
    if (fs::exists(database / kNotes) && std::distance(fs::directory_iterator(database), {}) == 1)
      fs::remove(database / kNotes);
    const bool exists = fs::exists(database) && !fs::is_empty(database);
    if (!exists && changes.at("declared").empty()) {
      fs::remove_all(work);
      return 0;
    }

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
      apply(database, backup, work, exists, changes, comparator, change);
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
  return 0;
}
