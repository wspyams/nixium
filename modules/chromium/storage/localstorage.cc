// Sets values in the localStorage of websites while the browser is closed:
//
//   nixium-localstorage <profile>/Local Storage/leveldb <backup> < changes.json
//
//   {"declared": {"<origin>": {"<key>": "text", "<other key>": {"part": "of a JSON object"}}}}
//
// All websites share this database, with their logins. So whatever differs from what is known here
// is an error, and then nothing changes. The backup, `<backup>.json`, only has the values that this
// replaced, and no message shows any.
//
// What it wrote before is in a record of its own, so that it stays with the data. The browser
// ignores that one, but could not clean up the directory if there were a file of ours in it

#include "storage.h"
#include "text.h"

#include <algorithm>
#include <chrono>
#include <optional>
#include <set>

using namespace std::string_literals;
// Keeps the order of names, which a website could rely on
using Record = nlohmann::ordered_json;
using Changes = std::map<std::string, std::optional<std::string>>;

const std::string kNotesKey = "NIXIUM";
constexpr size_t kQuota = 10 * 1024 * 1024;

leveldb::ReadOptions verified() {
  leveldb::ReadOptions options;
  options.verify_checksums = true;
  return options;
}

std::optional<std::string> get(leveldb::DB& db, const std::string& key) {
  std::string value;
  const leveldb::Status status = db.Get(verified(), key, &value);
  if (status.IsNotFound()) return {};
  check(status);
  return value;
}

// A byte says whether a text is in Latin-1 or in UTF-16, least significant byte first

std::string encode(const std::string& text) {
  const std::u16string units = toUtf16(text);
  const bool isLatin =
      std::all_of(units.begin(), units.end(), [](char16_t unit) { return unit < 0x100; });
  std::string result(1, isLatin ? '\1' : '\0');
  for (const char16_t unit : units) {
    result += char(unit);
    if (!isLatin) result += char(unit >> 8);
  }
  return result;
}

std::string decode(const std::string& data) {
  Reader reader(data);
  const uint8_t format = reader.byte();
  if (format > 1) fail("has a format that is not known");
  std::u16string units;
  while (!reader.empty()) units += char16_t(reader.integer(format == 1 ? 1 : 2));
  return toUtf8(units);
}

std::string textOf(const json& value) {
  return value.is_string() ? value.get<std::string>() : value.dump();
}

std::optional<Record> parseObject(const std::string& text) {
  try {
    Record value = Record::parse(text, [](int depth, auto, auto&) {
      if (depth > kMaxDepth) fail("is nested too deeply");
      return true;
    });
    if (value.is_object()) return value;
  } catch (const std::exception&) {
    // The message would show a part of the text
  }
  return {};
}

// What is declared, without what the website already has like that and did not get from here
json ownPart(const Record& value, const json& previous, const json& declared) {
  json result = json::object();
  for (const auto& [name, inner] : declared.items()) {
    const Record current = value.value(name, Record());
    const json was = previous.value(name, json());
    if (inner.is_object() && !inner.empty()) {
      const json part = ownPart(current.is_object() ? current : Record::object(),
                                was.is_object() ? was : json::object(), inner);
      if (!part.empty()) result[name] = part;
    } else if (previous.contains(name) || !value.contains(name) || json(current) != inner) {
      result[name] = inner;
    }
  }
  return result;
}

std::optional<std::string> change(const std::optional<std::string>& stored,
                                  const std::optional<json>& previous,
                                  const std::optional<json>& declared, std::optional<json>& note) {
  const bool wasMerged = previous && previous->is_object();
  std::optional<Record> value;
  if (stored) value = parseObject(*stored);
  const bool isUnchanged =
      stored && previous &&
      (wasMerged ? value && !previous->empty() && json(*value) == *previous
                 : *stored == textOf(*previous));

  if (!declared) {
    if (isUnchanged) return {};
    if (!wasMerged || !value) return stored;
    Record rest = *value;
    removeStale(rest, *previous, json::object());
    return rest == *value ? stored : rest.dump();
  }
  if (!declared->is_object()) {
    if (stored && !isUnchanged && (!previous || wasMerged))
      fail("exists already, and not from here");
    note = declared;
    return textOf(*declared);
  }

  const bool isNew = !stored || (isUnchanged && !wasMerged);
  if (isNew) value = Record::object();
  if (!value) fail("is not a JSON object");
  const Record before = *value;
  const json was = wasMerged ? *previous : json::object();
  removeStale(*value, was, *declared);
  note = ownPart(*value, was, *declared);
  merge(*value, *declared, "");
  return isNew || *value != before ? value->dump() : stored;
}

void checkMetadata(const std::string& data, const std::string& tags) {
  Reader reader(data);
  for (const char tag : tags) {
    if (reader.byte() != tag) fail("has damaged metadata");
    reader.varint();
  }
  if (!reader.empty()) fail("has damaged metadata");
}

// The browser keeps the time of the last change and the size of all records
void changeMetadata(leveldb::DB& db, const std::string& origin, Changes& changes) {
  const std::string start = "_" + origin + "\0"s, modified = "META:" + origin,
                    accessed = "METAACCESS:" + origin;
  size_t size = 0, stored = 0;
  std::unique_ptr<leveldb::Iterator> entry(db.NewIterator(verified()));
  for (entry->Seek(start); entry->Valid() && entry->key().starts_with(start); entry->Next()) {
    stored++;
    if (!changes.contains(entry->key().ToString()))
      size += entry->key().size() - start.size() + entry->value().size();
  }
  check(entry->status());
  for (const auto& [key, value] : changes)
    if (key.starts_with(start) && value) size += key.size() - start.size() + value->size();
  if (size > kQuota) fail("has no space left for this");

  const auto metadata = get(db, modified), access = get(db, accessed);
  if (metadata) checkMetadata(*metadata, "\x08\x10");
  if (access) checkMetadata(*access, "\x08");
  if (stored && !metadata) fail("has damaged metadata");
  if (size == 0) {
    changes[modified] = changes[accessed] = {};
    return;
  }
  // In microseconds since 1601
  const auto time = std::chrono::duration_cast<std::chrono::microseconds>(
                        std::chrono::system_clock::now().time_since_epoch()) +
                    std::chrono::seconds(11644473600);
  changes[modified] = "\x08" + varint(time.count()) + "\x10" + varint(size);
}

json parseValues(const std::string& text, const std::string& name) {
  const json values = json::parse(text, nullptr, false);
  if (!values.is_object() ||
      !std::all_of(values.begin(), values.end(), [](const json& keys) { return keys.is_object(); }))
    fail(name + " is damaged");
  return values;
}

json notesIn(leveldb::DB& db) {
  const auto notes = get(db, kNotesKey);
  return notes ? parseValues(*notes, "the record of what is from here") : json::object();
}

Changes changesFor(leveldb::DB& db, const json& declared) {
  if (get(db, "VERSION") != "1") fail("the database has a format that is not known");
  const json previous = notesIn(db);
  std::map<std::string, std::set<std::string>> all;
  for (const json* tree : {&previous, &declared})
    for (const auto& [origin, keys] : tree->items())
      for (const auto& [name, _] : keys.items()) all[origin].insert(name);

  Changes changes;
  json notes = json::object();
  for (const auto& [origin, keys] : all) {
    Changes ofOrigin;
    for (const auto& name : keys) {
      const auto valueIn = [&](const json& tree) -> std::optional<json> {
        const auto pointer = json::json_pointer() / origin / name;
        if (tree.contains(pointer)) return tree[pointer];
        return {};
      };
      const std::string key = "_" + origin + "\0"s + encode(name);
      const auto data = get(db, key);
      const auto was = valueIn(previous), wanted = valueIn(declared);
      try {
        std::optional<std::string> text;
        if (data) try {
            text = decode(*data);
          } catch (const std::exception&) {
            if (wanted) fail("has a value that is not known");
            continue;
          }
        std::optional<json> note;
        const auto next = change(text, was, wanted, note);
        if (note) notes[origin][name] = *note;
        if (next != text) ofOrigin[key] = next ? std::optional(encode(*next)) : std::nullopt;
      } catch (const std::exception& error) {
        fail(origin + ": " + name + ": " + error.what());
      }
    }
    if (ofOrigin.empty()) continue;
    try {
      changeMetadata(db, origin, ofOrigin);
    } catch (const std::exception& error) {
      fail(origin + ": " + error.what());
    }
    changes.merge(ofOrigin);
  }
  if (notes != previous)
    changes[kNotesKey] = notes.empty() ? std::nullopt : std::optional(notes.dump());
  return changes;
}

// Replaces files instead of writing into them. A table that the browser had not finished keeps its
// name free for the next one, and here it is the same file as the original
class ReplacingEnv : public leveldb::EnvWrapper {
 public:
  using EnvWrapper::EnvWrapper;
  leveldb::Status NewWritableFile(const std::string& path, leveldb::WritableFile** file) override {
    if (FileExists(path)) {
      const leveldb::Status status = RemoveFile(path);
      if (!status.ok()) return status;
    }
    return EnvWrapper::NewWritableFile(path, file);
  }
};

std::unique_ptr<leveldb::DB> openCopy(const fs::path& path, bool create) {
  static ReplacingEnv env(leveldb::Env::Default());
  leveldb::Options options;
  options.env = &env;
  options.create_if_missing = create;
  options.paranoid_checks = true;
  leveldb::DB* db;
  check(leveldb::DB::Open(options, path, &db));
  return std::unique_ptr<leveldb::DB>(db);
}

bool isTable(const fs::path& path) {
  return path.extension() == ".ldb" || path.extension() == ".sst";
}

// Tables never change once they are written, so a second name for them is as good as a copy
void snapshot(const fs::path& from, const fs::path& to) {
  fs::create_directories(to);
  for (const auto& entry : fs::directory_iterator(from)) {
    const fs::path name = entry.path().filename();
    if (name == "LOCK") continue;
    if (isTable(name))
      fs::create_hard_link(entry, to / name);
    else
      fs::copy(entry, to / name);
  }
  fs::permissions(to, fs::status(from).permissions());
}

// Everything that the change does not name has to be the same as in the original
void verify(leveldb::DB& original, leveldb::DB& db, const Changes& changes) {
  for (const auto& [key, value] : changes)
    if (get(db, key) != value) fail("the written data differs");
  leveldb::ReadOptions options = verified();
  options.fill_cache = false;
  std::unique_ptr<leveldb::Iterator> before(original.NewIterator(options)),
      after(db.NewIterator(options));
  const auto skip = [&](leveldb::Iterator& entry) {
    while (entry.Valid() && changes.contains(entry.key().ToString())) entry.Next();
  };
  for (before->SeekToFirst(), after->SeekToFirst();; before->Next(), after->Next()) {
    skip(*before);
    skip(*after);
    if (!before->Valid() || !after->Valid()) break;
    if (before->key() != after->key() || before->value() != after->value())
      fail("the data of other websites differs");
  }
  check(before->status());
  check(after->status());
  if (before->Valid() || after->Valid()) fail("the data of other websites differs");
}

void backUp(leveldb::DB& original, const Changes& changes, const fs::path& path) {
  const json notes = notesIn(original);
  const json before =
      fs::exists(path) ? parseValues(contents(path), path.string()) : json::object();
  json backup = before;
  for (const auto& [key, _] : changes) {
    const auto data = get(original, key);
    if (key[0] != '_' || !data) continue;
    const size_t end = key.find('\0');
    const std::string origin = key.substr(1, end - 1), name = decode(key.substr(end + 1)),
                      text = decode(*data);
    const auto pointer = json::json_pointer() / origin / name;
    if (backup.contains(pointer)) continue;
    if (notes.contains(pointer) && textOf(notes[pointer]) == text) continue;
    backup[origin][name] = text;
  }
  if (backup == before) return;
  const fs::path partial = path.string() + ".new";
  std::ofstream file(partial);
  file << backup.dump(2) << "\n" << std::flush;
  if (!file) fail("cannot write " + partial.string());
  flush(partial);
  fs::rename(partial, path);
  flush(path.parent_path());
}

// The size and time of the directory and of all files but the tables, which never change. One of these
// does with everything that the browser writes
using State = std::map<fs::path, std::pair<uintmax_t, fs::file_time_type>>;
State stateOf(const fs::path& database) {
  State state;
  state[database] = {0, fs::last_write_time(database)};
  for (const auto& entry : fs::directory_iterator(database))
    if (!isTable(entry)) state[entry.path()] = {entry.file_size(), entry.last_write_time()};
  return state;
}

// While this holds the lock, a browser cannot open the database. One that waits for more than a
// second takes it for a broken one and deletes it, so whatever takes long is given up
void replace(const fs::path& database, const State& state, const fs::path& work) {
  leveldb::FileLock* held;
  check(leveldb::Env::Default()->LockFile(database / "LOCK", &held));
  const auto start = std::chrono::steady_clock::now();
  try {
    for (const auto& [path, was] : state) {
      const uintmax_t size = path == database ? 0 : fs::file_size(path);
      if (State::mapped_type(size, fs::last_write_time(path)) != was)
        fail("the browser has used the database meanwhile");
      if (std::chrono::steady_clock::now() - start > std::chrono::milliseconds(100))
        fail("the disk is too slow now, so this waits for a later start");
    }
    exchange(work, database);
  } catch (...) {
    leveldb::Env::Default()->UnlockFile(held);
    throw;
  }
  leveldb::Env::Default()->UnlockFile(held);
}

void apply(const fs::path& database, const fs::path& backup, const fs::path& work,
           const fs::path& original, const json& declared) {
  const bool exists = fs::exists(database);
  State state;
  if (exists) {
    state = stateOf(database);
    snapshot(database, work);
  }
  auto db = openCopy(work, !exists);
  if (!exists) check(db->Put({}, "VERSION", "1"));
  const Changes changes = changesFor(*db, declared);
  if (changes.empty()) return;

  leveldb::WriteBatch batch;
  for (const auto& [key, value] : changes)
    if (value)
      batch.Put(key, *value);
    else
      batch.Delete(key);
  check(db->Write({}, &batch));
  db.reset();

  if (exists) {
    snapshot(database, original);
    db = openCopy(work, false);
    const auto before = openCopy(original, false);
    verify(*before, *db, changes);
    backUp(*before, changes, backup);
    db.reset();
  }
  flushAll(work);

  if (!exists) {
    fs::create_directories(database.parent_path());
    fs::rename(work, database);
    flush(database.parent_path());
    return;
  }
  replace(database, state, work);
}

int main(int argc, char** argv) {
  if (argc != 3) {
    std::cerr << "usage: nixium-localstorage <database> <backup> < changes.json\n";
    return 2;
  }
  fs::path database = argv[1];
  const fs::path backup = argv[2];
  const fs::path work = backup.string() + ".new", original = backup.string() + ".original";
  try {
    const json declared = json::parse(std::cin).at("declared");
    if (fs::is_symlink(database) || fs::is_symlink(database.parent_path()))
      fail("is a link, which is not supported");
    database = fs::weakly_canonical(database);
    const fs::path directory = database.parent_path();
    if (fs::exists(directory.parent_path() / "LocalStorage"))
      fail("the browser keeps this in SQLite, which is not supported yet");
    if (!fs::exists(database)) {
      if (declared.empty()) return 0;
      // What is here instead can be a database that the browser was about to put in place
      if (fs::exists(directory) && !fs::is_empty(directory))
        fail("is missing, so this waits for a later start");
    }

    umask(077);
    fs::create_directories(backup.parent_path());
    // Another instance would use the same work directory
    lock(backup.string() + ".lock");
    const auto cleanUp = [&] {
      fs::remove_all(original);
      if (fs::exists(database)) discardOriginal(database, work);
      fs::remove_all(work);
    };
    cleanUp();
    try {
      apply(database, backup.string() + ".json", work, original, declared);
    } catch (...) {
      std::error_code ignored;
      fs::remove_all(original, ignored);
      fs::remove_all(work, ignored);
      throw;
    }
    try {
      cleanUp();
    } catch (const std::exception& error) {
      std::cerr << database.string() << ": " << error.what() << "\n";
    }
  } catch (const std::exception& error) {
    std::cerr << database.string() << ": " << error.what() << "\n";
    return 1;
  }
  return 0;
}
