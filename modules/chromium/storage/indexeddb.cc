// The same as storage.cc for the IndexedDB of an extension, which holds more than JSON:
//
//   nixium-indexeddb <profile>/IndexedDB/<origin>.indexeddb.leveldb <backup> < changes.json
//
//   {"declared": {"<database>": {"<store>": {"<key>": {"name": "value"}}}}}
//
// What it wrote before is in a file next to the data. A record that is not there belongs to the
// user.
//
// The format is internal to Chromium. Whatever differs from what is known here is an error, and
// then nothing changes

#include "storage.h"

#include <snappy.h>
#include <string.h>

#include <bit>
#include <chrono>
#include <cmath>
#include <optional>
#include <string_view>
#include <vector>

using std::string_view;
// Keeps the order of names, which is part of a record
using Record = nlohmann::ordered_json;
using namespace std::string_literals;

static_assert(std::endian::native == std::endian::little);

constexpr uint64_t kSchemaVersion = 5;
constexpr uint8_t kBlinkVersion = 21, kV8Version = 16;
// Chromium puts larger values into files of their own
constexpr size_t kMaxInlineSize = 65536;
// Keeps damaged data from exhausting the stack
constexpr int kMaxDepth = 1000;

[[noreturn]] void fail(const std::string& message) {
  throw std::runtime_error(message);
}

class Reader {
 public:
  explicit Reader(string_view data) : data_(data) {
  }

  bool empty() const {
    return data_.empty();
  }

  string_view take(uint64_t size) {
    if (size > data_.size()) fail("the data ends too early");
    const string_view result = data_.substr(0, size);
    data_.remove_prefix(size);
    return result;
  }

  uint8_t byte() {
    return take(1)[0];
  }

  uint64_t integer(size_t size) {
    if (size > 8) fail("an integer is too long");
    uint64_t result = 0;
    const string_view bytes = take(size);
    for (size_t i = 0; i < size; i++) result |= uint64_t(uint8_t(bytes[i])) << (8 * i);
    if (result >> 63) fail("an integer is negative");
    return result;
  }

  uint64_t varint() {
    uint64_t result = 0;
    for (int shift = 0; shift < 63; shift += 7) {
      const uint8_t next = byte();
      result |= uint64_t(next & 0x7f) << shift;
      if (!(next & 0x80)) return result;
    }
    fail("an integer is too long");
  }

  double number() {
    double result;
    memcpy(&result, take(sizeof result).data(), sizeof result);
    return result;
  }

  string_view text() {
    return take(2 * varint());
  }

  string_view rest() {
    return take(data_.size());
  }

 private:
  string_view data_;
};

std::string integer(uint64_t value) {
  std::string result;
  do {
    result += char(value);
    value >>= 8;
  } while (value);
  return result;
}

std::string varint(uint64_t value) {
  std::string result;
  for (; value >= 0x80; value >>= 7) result += char(value | 0x80);
  return result + char(value);
}

std::string number(double value) {
  return std::string(reinterpret_cast<const char*>(&value), sizeof value);
}

// The standard library converts these only for paths, and fails for what is not valid
std::u16string toUtf16(const std::string& text) {
  return fs::path(text).u16string();
}

std::string toUtf8(const std::u16string& text) {
  return fs::path(text).string();
}

std::string bigEndian(const std::u16string& text) {
  std::string result;
  for (const char16_t unit : text) {
    result += char(unit >> 8);
    result += char(unit);
  }
  return result;
}

std::string text(const std::string& value) {
  const std::u16string units = toUtf16(value);
  return varint(units.size()) + bigEndian(units);
}

// The keys of LevelDB: which database, object store and index, then what is in it

struct Prefix {
  uint64_t database, store, index;
  auto operator<=>(const Prefix&) const = default;
};

Prefix prefix(Reader& key) {
  const uint8_t sizes = key.byte();
  const uint64_t database = key.integer((sizes >> 5) + 1);
  const uint64_t store = key.integer((sizes >> 2 & 7) + 1);
  return {database, store, key.integer((sizes & 3) + 1)};
}

std::string encode(const Prefix& prefix) {
  const std::string database = integer(prefix.database), store = integer(prefix.store),
                    index = integer(prefix.index);
  return char((database.size() - 1) << 5 | (store.size() - 1) << 2 | (index.size() - 1)) +
         database + store + index;
}

enum Index { kRecords = 1, kExists = 2, kBlobs = 3, kFirstIndex = 30 };
enum Global { kSchema = 0, kDataVersion = 2, kScopes = 50, kDatabaseNames = 201 };
enum Database { kUserVersion = 4, kStoreMetadata = 50, kIndexMetadata = 100, kStoreNames = 200 };
enum Store { kKeyPath = 1, kAutoIncrement = 2, kLastVersion = 4 };
enum KeyType { kString = 1, kDate = 2, kNumber = 3, kArray = 4, kBinary = 6 };

template <typename T>
int order(const T& a, const T& b) {
  return a < b ? -1 : b < a;
}

int compareUserKeys(Reader& a, Reader& b, int depth = 0) {
  if (depth > kMaxDepth) fail("a key is nested too deeply");
  const uint8_t typeA = a.byte(), typeB = b.byte();
  if (typeA > kBinary || typeB > kBinary) fail("a key has an unknown type");
  constexpr int kOrder[] = {7, 4, 3, 2, 6, 0, 5};
  if (typeA != typeB) return order(kOrder[typeA], kOrder[typeB]);
  switch (typeA) {
    case kString: {
      const string_view textA = a.text(), textB = b.text();
      return order(textA, textB);
    }
    case kBinary: {
      const string_view bytesA = a.take(a.varint()), bytesB = b.take(b.varint());
      return order(bytesA, bytesB);
    }
    case kDate:
    case kNumber: {
      const double numberA = a.number(), numberB = b.number();
      return order(numberA, numberB);
    }
    case kArray: {
      const uint64_t sizeA = a.varint(), sizeB = b.varint();
      for (uint64_t i = 0; i < std::min(sizeA, sizeB); i++)
        if (const int result = compareUserKeys(a, b, depth + 1)) return result;
      return order(sizeA, sizeB);
    }
  }
  return 0;
}

// b: a byte, v: a varint, t: a text, r: all the rest
int compareFields(Reader& a, Reader& b, string_view fields) {
  for (const char field : fields) {
    int result = 0;
    if (field == 'b') {
      result = order(a.byte(), b.byte());
    } else if (field == 'v') {
      result = order(a.varint(), b.varint());
    } else {
      const string_view partA = field == 't' ? a.text() : a.rest();
      const string_view partB = field == 't' ? b.text() : b.rest();
      result = order(partA, partB);
    }
    if (result) return result;
  }
  return 0;
}

int compare(Reader& a, Reader& b) {
  const Prefix prefixA = prefix(a), prefixB = prefix(b);
  if (prefixA != prefixB) return prefixA < prefixB ? -1 : 1;
  const auto& [database, store, index] = prefixA;

  if (store == 0) {
    if (index != 0) fail("a key has an unknown type");
    const uint8_t type = a.byte(), typeB = b.byte();
    if (type != typeB) return order(type, typeB);
    if (type < (database ? 6 : 7)) return 0;
    static const std::map<int, string_view> kGlobal = {
        {kScopes, "r"}, {100, "v"}, {kDatabaseNames, "tt"}};
    static const std::map<int, string_view> kDatabase = {{kStoreMetadata, "vb"},
                                                         {kIndexMetadata, "vvb"},
                                                         {150, "v"},
                                                         {151, "vv"},
                                                         {kStoreNames, "t"},
                                                         {201, "vt"}};
    const auto& fields = database ? kDatabase : kGlobal;
    if (!fields.contains(type)) fail("a key has an unknown type");
    return compareFields(a, b, fields.at(type));
  }

  if (database == 0) fail("a key has an unknown type");
  if (index >= kRecords && index <= kBlobs) return compareUserKeys(a, b);
  if (index < kFirstIndex) fail("a key has an unknown type");
  if (const int result = compareUserKeys(a, b)) return result;
  const uint64_t sequenceA = a.varint(), sequenceB = b.varint();
  if (const int result = compareUserKeys(a, b)) return result;
  return order(sequenceA, sequenceB);
}

class Comparator : public leveldb::Comparator {
 public:
  // Any order does for unknown keys: an exception cannot pass through LevelDB, and `changed`
  // refuses them later
  int Compare(const leveldb::Slice& a, const leveldb::Slice& b) const override {
    try {
      Reader readerA({a.data(), a.size()}), readerB({b.data(), b.size()});
      return compare(readerA, readerB);
    } catch (const std::runtime_error&) {
      return a.compare(b);
    }
  }
  const char* Name() const override {
    return "idb_cmp1";
  }
  void FindShortestSeparator(std::string*, const leveldb::Slice&) const override {
  }
  void FindShortSuccessor(std::string*) const override {
  }
};

void checkKey(const std::string& key) {
  Reader a(key), b(key);
  compare(a, b);
  if (!a.empty()) fail("a key has an unknown type");
}

Record decodeText(Reader& data, uint8_t tag) {
  const string_view bytes = data.take(data.varint());
  std::u16string text;
  if (tag == '"') {
    for (const char unit : bytes) text += char16_t(uint8_t(unit));
  } else {
    if (bytes.size() % 2) fail("a text is damaged");
    text.resize(bytes.size() / 2);
    memcpy(text.data(), bytes.data(), bytes.size());
  }
  return toUtf8(text);
}

uint8_t tagOf(Reader& data) {
  uint8_t tag;
  while ((tag = data.byte()) == 0) {
  }
  return tag;
}

Record decodeValue(Reader& data, uint8_t tag, int depth) {
  if (depth > kMaxDepth) fail("is nested too deeply");
  switch (tag) {
    case '0':
      return nullptr;
    case 'T':
      return true;
    case 'F':
      return false;
    case 'I': {
      const uint64_t value = data.varint();
      if (value > UINT32_MAX) fail("a number is damaged");
      return int64_t(value >> 1) ^ -int64_t(value & 1);
    }
    case 'N': {
      const double value = data.number();
      if (!std::isfinite(value)) fail("holds a number that JSON cannot");
      return value;
    }
    case '"':
    case 'c':
      return decodeText(data, tag);
    case 'o': {
      Record object = Record::object();
      while ((tag = tagOf(data)) != '{') {
        const Record name = decodeValue(data, tag, depth + 1);
        if (!name.is_string() && !name.is_number_integer()) fail("a name is damaged");
        const std::string key = name.is_string() ? name.get<std::string>() : name.dump();
        if (object.contains(key)) fail("a name is there twice");
        object[key] = decodeValue(data, tagOf(data), depth + 1);
      }
      if (data.varint() != object.size()) fail("an object is damaged");
      return object;
    }
    case 'A': {
      Record array = Record::array();
      const uint64_t size = data.varint();
      for (uint64_t i = 0; i < size; i++)
        array.push_back(decodeValue(data, tagOf(data), depth + 1));
      if (tagOf(data) != '$' || data.varint() != 0 || data.varint() != size)
        fail("holds a list with names");
      return array;
    }
    // The same by position. V8 writes a list like this once it was read from a database
    case 'a': {
      Record array = Record::array();
      const uint64_t size = data.varint();
      while ((tag = tagOf(data)) != '@') {
        if (decodeValue(data, tag, depth + 1) != array.size()) fail("holds a list with gaps");
        array.push_back(decodeValue(data, tagOf(data), depth + 1));
      }
      if (array.size() != size || data.varint() != size || data.varint() != size)
        fail("holds a list with gaps");
      return array;
    }
  }
  fail("holds more than JSON");
}

double toDouble(const json& value) {
  const double real = value;
  // Compared as integers, because JSON compares both as this type
  const bool isExact = value.is_number_unsigned()
                           ? real < 0x1p64 && uint64_t(real) == value.get<uint64_t>()
                           : !value.is_number_integer() || int64_t(real) == value.get<int64_t>();
  if (!isExact) fail("a number is too large");
  return real;
}

void encodeValue(const Record& value, std::string& data) {
  if (value.is_null()) {
    data += '0';
  } else if (value.is_boolean()) {
    data += value ? 'T' : 'F';
  } else if (value.is_number()) {
    const double real = toDouble(value);
    const int32_t whole = std::fabs(real) < (1 << 30) ? int32_t(real) : 0;
    if (whole == real && !(whole == 0 && std::signbit(real)))
      data += 'I' + varint(uint32_t(whole) << 1 ^ uint32_t(whole >> 31));
    else
      data += 'N' + number(real);
  } else if (value.is_string()) {
    const std::u16string text = toUtf16(value);
    if (std::all_of(text.begin(), text.end(), [](char16_t unit) { return unit < 0x100; })) {
      data += '"' + varint(text.size());
      for (const char16_t unit : text) data += char(unit);
    } else {
      const std::string size = varint(2 * text.size());
      // V8 reads these at even addresses only
      if ((data.size() + 1 + size.size()) % 2) data += '\0';
      data += 'c' + size;
      data.append(reinterpret_cast<const char*>(text.data()), 2 * text.size());
    }
  } else if (value.is_object()) {
    data += 'o';
    for (const auto& [name, inner] : value.items()) {
      encodeValue(name, data);
      encodeValue(inner, data);
    }
    data += '{' + varint(value.size());
  } else {
    data += 'A' + varint(value.size());
    for (const Record& inner : value) encodeValue(inner, data);
    data += "$\0"s + varint(value.size());
  }
}

// What Blink writes around them: its version, 12 bytes about a trailer that JSON never has, and the
// version of V8
const std::string kHeader =
    "\xff"s + char(kBlinkVersion) + "\xfe" + std::string(12, '\0') + "\xff" + char(kV8Version);
const std::string kCompressed = "\xff\x11\x02", kInFile = "\xff\x11\x01";

Record decode(string_view data) {
  std::string uncompressed;
  if (data.starts_with(kInFile)) fail("is in a file of its own");
  if (data.starts_with(kCompressed)) {
    data.remove_prefix(kCompressed.size());
    if (!snappy::IsValidCompressedBuffer(data.data(), data.size())) fail("is damaged");
    snappy::Uncompress(data.data(), data.size(), &uncompressed);
    data = uncompressed;
  }
  if (!data.starts_with(kHeader)) fail("has a format that is not known");
  Reader reader(data.substr(kHeader.size()));
  Record value = decodeValue(reader, tagOf(reader), 0);
  if (!reader.empty()) fail("has more data than expected");
  return value;
}

std::string encode(const Record& value) {
  std::string data = kHeader;
  encodeValue(value, data);
  if (data.size() >= kMaxInlineSize) {
    std::string compressed;
    snappy::Compress(data.data(), data.size(), &compressed);
    if (compressed.size() <= data.size() * 0.9) data = kCompressed + compressed;
  }
  if (data.size() > kMaxInlineSize) fail("is too large");
  if (json(decode(data)) != json(value)) fail("cannot be stored");
  return data;
}

std::string get(const Data& data, const std::string& key) {
  const auto entry = data.find(key);
  if (entry == data.end()) fail("the database is not complete");
  return entry->second;
}

uint64_t getInteger(const Data& data, const std::string& key) {
  const std::string value = get(data, key);
  if (value.empty()) fail("the database is not complete");
  return Reader(value).integer(value.size());
}

std::vector<std::pair<std::string, std::string>> startingWith(const Data& data,
                                                              const std::string& start) {
  std::vector<std::pair<std::string, std::string>> result;
  for (auto entry = data.lower_bound(start); entry != data.end() && entry->first.starts_with(start);
       ++entry)
    result.emplace_back(entry->first.substr(start.size()), entry->second);
  return result;
}

const std::string kGlobal = encode(Prefix{0, 0, 0});

void checkDatabase(const Data& data) {
  for (const auto& [key, _] : data) checkKey(key);
  if (getInteger(data, kGlobal + char(kSchema)) != kSchemaVersion ||
      getInteger(data, kGlobal + char(kDataVersion)) !=
          (uint64_t(kV8Version) << 32 | kBlinkVersion))
    fail("the database has a format that is not known");
  // What the browser has begun, it reverts or ends at its next start, over what is written here
  for (const auto& [key, _] : startingWith(data, kGlobal + char(kScopes)))
    if (key != "\0"s) fail("the browser has not ended a change, so this waits for a later start");
}

std::optional<uint64_t> findDatabase(const Data& data, const std::string& name) {
  std::optional<uint64_t> result;
  for (const auto& [key, value] : startingWith(data, kGlobal + char(kDatabaseNames))) {
    Reader reader(key);
    reader.text();
    if (reader.text() != bigEndian(toUtf16(name))) continue;
    if (result || value.empty()) fail(name + ": is there twice");
    result = Reader(value).integer(value.size());
  }
  if (!result) return result;
  const std::string version = get(data, encode(Prefix{*result, 0, 0}) + char(kUserVersion));
  if (Reader(version).varint() == 0) fail(name + ": is not complete");
  return result;
}

struct ObjectStore {
  json id;  // with that of its database, and both are never used again
  std::string metadata, records, exists, blobs;
  std::optional<std::string> keyPath;
  bool isCounting, hasNumbers = false, hasTexts = false, hasOthers = false;
};

std::optional<ObjectStore> findStore(const Data& data, uint64_t database, const std::string& name) {
  const std::string metadata = encode(Prefix{database, 0, 0});
  const std::string nameKey = metadata + char(kStoreNames) + text(name);
  if (!data.contains(nameKey)) return {};
  const uint64_t id = getInteger(data, nameKey);
  if (!startingWith(data, metadata + char(kIndexMetadata) + varint(id)).empty())
    fail(name + ": has indexes");

  ObjectStore store = {{database, id},
                       metadata + char(kStoreMetadata) + varint(id),
                       encode(Prefix{database, id, kRecords}),
                       encode(Prefix{database, id, kExists}),
                       encode(Prefix{database, id, kBlobs}),
                       {},
                       false};
  store.isCounting = get(data, store.metadata + char(kAutoIncrement)) == "\1";
  const std::string path = get(data, store.metadata + char(kKeyPath));
  if (path != "\0\0\0"s) {
    Reader reader(path);
    if (reader.take(3) != "\0\0\1"s) fail(name + ": has several keys");
    const string_view text = reader.text();
    std::u16string units;
    for (size_t i = 0; i < text.size(); i += 2)
      units += char16_t(uint8_t(text[i]) << 8 | uint8_t(text[i + 1]));
    store.keyPath = toUtf8(units);
    if (store.keyPath->empty() || store.keyPath->find('.') != std::string::npos || !reader.empty())
      fail(name + ": has a key that is not a simple one");
  }
  for (const auto& [key, _] : startingWith(data, store.records)) {
    if (key[0] == kNumber)
      store.hasNumbers = true;
    else if (key[0] == kString)
      store.hasTexts = true;
    else
      store.hasOthers = true;
  }
  return store;
}

json keyOf(const ObjectStore& store, const std::string& name) {
  const json number = json::parse(name, nullptr, false);
  if (store.isCounting || (store.hasNumbers && !store.hasTexts && !store.hasOthers)) {
    // One spelling for each number, or two names would be the same record
    if (!number.is_number() || number.dump() != name ||
        (number.is_number_float() && std::trunc(number.get<double>()) == number))
      fail("this store has numbers as its keys");
    toDouble(number);
    return number;
  }
  char* end;
  strtod(name.c_str(), &end);
  const bool looksLikeNumber = end != name.c_str() && *end == '\0';
  if (looksLikeNumber && (store.hasNumbers || !store.hasTexts))
    fail("can be a number or a text in this store");
  return name;
}

void change(Data& data, const ObjectStore& store, const json& key, const json& previous,
            const json& declared) {
  const std::string encodedKey = key.is_number() ? char(kNumber) + number(toDouble(key))
                                                 : char(kString) + text(key.get<std::string>());
  Record current;
  const auto stored = data.find(store.records + encodedKey);
  if (stored != data.end()) {
    if (previous.is_null()) fail("exists already, and not from here");
    Reader reader(stored->second);
    const uint64_t version = reader.varint();
    if (getInteger(data, store.exists + encodedKey) != version) fail("is damaged");
    try {
      if (data.contains(store.blobs + encodedKey)) fail("holds more than JSON");
      current = decode(reader.rest());
      encode(current);
    } catch (const std::runtime_error&) {
      if (declared.is_null()) return;
      throw;
    }
  } else if (data.contains(store.exists + encodedKey) || data.contains(store.blobs + encodedKey)) {
    fail("is damaged");
  } else if (!declared.is_null() && previous.is_null() && store.isCounting && !(key < 0)) {
    // Otherwise the store would have to count on from there
    fail("is new in a store that counts its records, so it needs a negative number");
  }

  if (declared.is_null()) {
    // A part of a record is of no use, so it goes as a whole or stays
    if (stored == data.end() || json(current) != previous) return;
    data.erase(store.records + encodedKey);
    data.erase(store.exists + encodedKey);
    return;
  }
  Record wanted = {{"", current}};
  if (stored != data.end()) removeStale(wanted, {{"", previous}}, {{"", declared}});
  merge(wanted, {{"", declared}}, "");
  if (stored != data.end() && wanted[""] == current) return;

  const std::string lastVersion = store.metadata + char(kLastVersion);
  const uint64_t version = getInteger(data, lastVersion) + 1;
  data[lastVersion] = integer(version);
  data[store.records + encodedKey] = varint(version) + encode(wanted[""]);
  data[store.exists + encodedKey] = integer(version);
}

// Changes with every new database at the same path: the browser does not delete the notes with it
int64_t identityOf(const fs::path& database) {
  const auto time = fs::last_write_time(database / "LOCK");
  return std::chrono::file_clock::to_sys(time).time_since_epoch().count();
}

Data changed(const Data& data, const json& changes, const fs::path& database,
             const fs::path& work) {
  if (data.empty()) fail("the extension has no IndexedDB yet, so this waits for a later start");
  checkDatabase(data);

  json previous = json::object(), next = json::object();
  if (fs::exists(work / kNotes)) {
    try {
      const json notes = json::parse(contents(work / kNotes));
      if (notes.at("identity") == identityOf(database)) previous = notes.at("records");
      for (const auto& stores : previous)
        for (const auto& records : stores)
          for (const auto& note : records)
            for (const char* part : {"store", "key", "value"}) note.at(part);
    } catch (const json::exception& error) {
      fail((database / kNotes).string() + " is damaged: " + error.what());
    }
  }
  const json& declared = changes.at("declared");
  json all = previous;
  all.update(declared, true);

  Data result = data;
  for (const auto& [databaseName, stores] : all.items()) {
    const auto id = findDatabase(data, databaseName);
    for (const auto& [storeName, records] : stores.items()) {
      const auto store = id ? findStore(data, *id, storeName) : std::nullopt;
      for (const auto& [name, _] : records.items()) {
        const auto pointer = json::json_pointer() / databaseName / storeName / name;
        const std::string path = databaseName + "/" + storeName + "/" + name;
        const bool isDeclared = declared.contains(pointer);
        if (!store && !isDeclared) continue;
        if (!store) fail(path + ": the extension has no such database or store");
        try {
          json note = previous.value(pointer, json::object());
          if (note.value("store", json()) != store->id) note.clear();
          if (note.empty() && !isDeclared) continue;
          const json key = note.empty() ? keyOf(*store, name) : note.at("key");
          json value;
          if (isDeclared) {
            value = declared[pointer];
            if (value.is_null()) fail("null is not a record");
            if (store->keyPath) {
              if (!value.is_object() || value.value(*store->keyPath, key) != key)
                fail("does not fit its key");
              value[*store->keyPath] = key;
            }
            next[databaseName][storeName][name] = {
                {"store", store->id}, {"key", key}, {"value", value}};
          }
          change(result, *store, key, note.value("value", json()), value);
        } catch (const std::runtime_error& error) {
          fail(path + ": " + error.what());
        }
      }
    }
  }
  if (result != data || next != previous) {
    std::ofstream notes(work / kNotes);
    notes << json({{"identity", identityOf(work)}, {"records", next}}) << std::flush;
    if (!notes) fail("cannot write its notes");
  }
  return result;
}

int main(int argc, char** argv) {
  const std::string suffix = ".indexeddb.leveldb", path = argc > 1 ? argv[1] : "";
  if (path.ends_with(suffix) && fs::exists(path.substr(0, path.size() - suffix.size()))) {
    std::cerr << path << ": the browser keeps this in SQLite, which is not supported yet\n";
    return 1;
  }
  static const Comparator comparator;
  return run(argc, argv, &comparator, changed);
}
