// Sets cookies while the browser is closed:
//
//   nixium-cookies <profile>/Cookies <backup> < changes.json
//
//   {"declared": {"<name>;<host><path>": {"name": "…", "value": {"_secret": "/run/token"}, …}}}
//
// All websites share this database, with their logins. So this only changes it in one transaction of
// SQLite, which the browser reverts if it was killed, and only touches the rows of declared cookies.
// Nothing is copied or exchanged, so there is no backup, and no message shows a value.
//
// A row with a plain value is one from here: the browser reads it like the others, but encrypts all
// that it writes itself. If a row has both, it deletes all cookies of the domain. What was declared
// is in a table of its own, with a hash instead of the value, and the browser ignores it

#include "storage.h"
#include "text.h"

#include <sqlite3.h>

#include <algorithm>
#include <random>
#include <set>
#include <vector>

class Database {
 public:
  explicit Database(const fs::path& path) {
    const int result = sqlite3_open_v2(path.c_str(), &db_, SQLITE_OPEN_READWRITE, nullptr);
    if (result != SQLITE_OK) {
      const std::string error = sqlite3_errmsg(db_);
      sqlite3_close(db_);
      fail(error);
    }
  }
  Database(const Database&) = delete;
  ~Database() {
    sqlite3_close(db_);
  }

  json query(const std::string& sql, const std::vector<json>& values = {}) {
    sqlite3_stmt* prepared;
    check(sqlite3_prepare_v2(db_, sql.c_str(), -1, &prepared, nullptr));
    const std::unique_ptr<sqlite3_stmt, int (*)(sqlite3_stmt*)> statement(prepared,
                                                                         sqlite3_finalize);
    int index = 0;
    for (const json& value : values) {
      index++;
      if (value.is_string()) {
        const auto& text = value.get_ref<const std::string&>();
        check(sqlite3_bind_text(prepared, index, text.data(), text.size(), SQLITE_TRANSIENT));
      } else {
        check(sqlite3_bind_int64(prepared, index, value.get<int64_t>()));
      }
    }
    json rows = json::array();
    int result;
    while ((result = sqlite3_step(prepared)) == SQLITE_ROW) {
      json row = json::array();
      for (int i = 0; i < sqlite3_column_count(prepared); i++) {
        if (sqlite3_column_type(prepared, i) == SQLITE_INTEGER) {
          row.push_back(sqlite3_column_int64(prepared, i));
        } else {
          const void* data = sqlite3_column_blob(prepared, i);
          row.push_back(std::string(static_cast<const char*>(data ? data : ""),
                                    sqlite3_column_bytes(prepared, i)));
        }
      }
      rows.push_back(row);
    }
    if (result != SQLITE_DONE) check(result);
    return rows;
  }

  void changeOne(const std::string& sql, const std::vector<json>& values) {
    query(sql, values);
    if (sqlite3_changes(db_) != 1) fail("a change has another effect than expected");
  }

 private:
  void check(int result) {
    if (result != SQLITE_OK) fail(sqlite3_errmsg(db_));
  }

  sqlite3* db_ = nullptr;
};

// Version 24 of net/extras/sqlite/sqlite_persistent_cookie_store.cc
const std::set<std::string> kColumns = {
    "creation_utc",    "encrypted_value", "expires_utc",  "has_cross_site_ancestor",
    "has_expires",     "host_key",        "is_httponly",  "is_persistent",
    "is_secure",       "last_access_utc", "name",         "last_update_utc",
    "path",            "priority",        "samesite",     "source_port",
    "source_scheme",   "source_type",     "value",        "top_frame_site_key"};

void checkFormat(Database& db) {
  if (db.query("PRAGMA quick_check").dump() != R"([["ok"]])") fail("the database is damaged");
  std::set<std::string> columns;
  for (const json& row : db.query("SELECT name FROM pragma_table_info('cookies')"))
    columns.insert(row[0]);
  const auto version = db.query(
      "SELECT CAST(value AS TEXT) FROM meta WHERE key IN ('version', 'last_compatible_version')");
  if (version.dump() != R"([["24"],["24"]])" || columns != kColumns)
    fail("the database has a format that is not known");
}

bool isCookieValue(const std::string& text) {
  return std::all_of(text.begin(), text.end(),
                     [](char unit) { return unit >= ' ' && unit <= '~' && unit != ';'; }) &&
         !text.starts_with(' ') && !text.ends_with(' ');
}

std::string hash(const std::string& text) {
  uint64_t result = 0xcbf29ce484222325;
  for (const char unit : text) result = (result ^ uint8_t(unit)) * 0x100000001b3;
  return std::to_string(result);
}

// In microseconds since 1601
int64_t toChromium(int64_t seconds) { return (seconds + 11644473600) * 1000000; }

// The browser looks for exactly these when it replaces or removes the cookie: one without a partition
// has no `top_frame_site_key`, but `has_cross_site_ancestor`
void insert(Database& db, const json& cookie, const std::string& value, int64_t now) {
  const int64_t last = now + 400 * 24 * 60 * 60;
  const json& expires = cookie.at("expires");
  const std::map<std::string, int> kSameSite = {{"none", 0}, {"lax", 1}, {"strict", 2}};
  db.changeOne(
      "INSERT INTO cookies (creation_utc, last_access_utc, last_update_utc, expires_utc, host_key, "
      "name, path, value, is_secure, is_httponly, samesite, source_scheme, source_port, "
      "encrypted_value, top_frame_site_key, has_cross_site_ancestor, has_expires, is_persistent, "
      "priority, source_type) "
      "VALUES (?1, ?1, ?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, x'', '', 1, 1, 1, 1, 3)",
      {toChromium(now), toChromium(expires.is_null() ? last : std::min(last, expires.get<int64_t>())),
       cookie.at("host"), cookie.at("name"), cookie.at("path"), value,
       int(cookie.at("secure").get<bool>()), int(cookie.at("httpOnly").get<bool>()),
       kSameSite.at(cookie.at("sameSite")), cookie.at("isHTTPS").get<bool>() ? 2 : 1,
       cookie.at("port")});
}

json change(Database& db, const json& note, const json& declared, const std::string& salt) {
  const int64_t now = std::chrono::duration_cast<std::chrono::seconds>(
                          std::chrono::system_clock::now().time_since_epoch())
                          .count();
  json next;
  std::string value;
  if (!declared.is_null() &&
      (declared.at("expires").is_null() || declared.at("expires") > now)) {
    const json& source = declared.at("value");
    if (isSecret(source)) {
      const auto text = readSecret(source.at("_secret").get<std::string>());
      if (!text || !isCookieValue(*text)) {
        std::cerr << "nixium: no value of a cookie in " << source.at("_secret") << "\n";
        return note;
      }
      value = *text;
    } else {
      value = source.get<std::string>();
    }
    next = declared;
    next["value"] = hash(salt + value);
  }

  const json& place = declared.is_null() ? note : declared;
  // Without partitioned cookies. The website can have one for each port, which only counts for few
  const json rows = db.query(
      "SELECT rowid, value, length(encrypted_value) FROM cookies WHERE host_key = ? AND name = ? AND "
      "path = ? AND top_frame_site_key = '' AND expires_utc > ?",
      {place.at("host"), place.at("name"), place.at("path"), toChromium(now)});
  const auto isOurs = [&](const json& row) {
    return !note.is_null() && row[2] == 0 &&
           note.at("value") == hash(salt + row[1].get<std::string>());
  };
  const auto remove = [&](const json& row) {
    db.changeOne("DELETE FROM cookies WHERE rowid = ?", {row[0]});
  };

  if (next.is_null()) {
    for (const json& row : rows)
      if (isOurs(row)) remove(row);
    return next;
  }
  if (!rows.empty() && note.is_null()) fail("exists already, and not from here");
  if (!rows.empty() && note == next) return next;
  // Also those that have ended, which still count for the index
  for (const json& row : db.query("SELECT rowid FROM cookies WHERE host_key = ? AND name = ? AND "
                                  "path = ? AND top_frame_site_key = ''",
                                  {place.at("host"), place.at("name"), place.at("path")}))
    remove(row);
  insert(db, declared, value, now);
  return next;
}

int main(int argc, char** argv) {
  if (argc != 3) {
    std::cerr << "usage: nixium-cookies <database> <backup> < changes.json\n";
    return 2;
  }
  const fs::path path = argv[1];
  const auto report = [&](const std::string& name, const std::exception& error) {
    std::cerr << path.string() << ": " << name << error.what() << "\n";
  };
  try {
    const json changes = json::parse(std::cin);
    const json& declared = changes.at("declared");
    if (!fs::exists(path)) {
      if (declared.empty()) return 0;
      fail("the browser has no cookies yet, so this waits for a later start");
    }

    Database db(path);
    // What is deleted could be a login. macOS leaves data in the cache of the disk without the last
    for (const char* setting : {"secure_delete = ON", "synchronous = FULL", "fullfsync = ON"})
      db.query(std::string("PRAGMA ") + setting);
    db.query("BEGIN IMMEDIATE");
    checkFormat(db);
    const bool hasNotes =
        !db.query("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'nixium'").empty();
    if (!hasNotes && declared.empty()) return 0;
    std::map<std::string, json> notes, all;
    std::string salt = std::to_string(std::random_device()()) + std::to_string(std::random_device()());
    if (hasNotes) {
      for (const json& row : db.query("SELECT key, note FROM nixium"))
        if (row[0] == "salt")
          salt = row[1];
        else
          notes[row[0]] = json::parse(row[1].get<std::string>());
    } else {
      db.query("CREATE TABLE nixium (key TEXT PRIMARY KEY, note TEXT NOT NULL)");
      db.changeOne("INSERT INTO nixium VALUES ('salt', ?)", {salt});
    }
    all = notes;
    for (const auto& [key, _] : declared.items()) all[key];

    std::map<std::string, json> next;
    for (const auto& [key, note] : all) {
      db.query("SAVEPOINT cookie");
      try {
        next[key] = change(db, note, declared.value(key, json()), salt);
      } catch (const std::exception& error) {
        db.query("ROLLBACK TO cookie");
        next[key] = note;
        report(key + ": ", error);
      }
      db.query("RELEASE cookie");
      if (next[key] == note) continue;
      if (next[key].is_null())
        db.changeOne("DELETE FROM nixium WHERE key = ?", {key});
      else
        db.changeOne("INSERT OR REPLACE INTO nixium VALUES (?, ?)", {key, next[key].dump()});
    }
    if (std::all_of(next.begin(), next.end(), [](const auto& entry) { return entry.second.is_null(); }))
      db.query("DROP TABLE nixium");
    checkFormat(db);
    db.query("COMMIT");
  } catch (const std::exception& error) {
    report("", error);
    return 1;
  }
  return 0;
}
