// Sets values in the storage of an extension while the browser is closed:
//
//   nixium-storage <database> <backup> < changes.json
//
//   {
//     "previous": {"options": {"autoUpdate": 7}},
//     "declared": {"theme": {"mode": "dark"}, "token": {"_secret": "/run/agenix/token"}}
//   }
//
// The database changes completely or not at all. The backup is its state before the first change

#include "storage.h"

#include <set>

json withSecrets(const json& declared, const json& known, json& set) {
  json result = json::object();
  for (const auto& [key, value] : declared.items()) {
    const json before = known.value(key, json::object());
    if (!isSecret(value)) {
      json inner = json::object();
      result[key] = value.is_object() ? withSecrets(value, before, inner) : value;
      if (!inner.empty()) set[key] = inner;
      continue;
    }
    const std::string path = value["_secret"];
    const auto text = readSecret(path);
    if (text)
      result[key] = *text;
    else
      std::cerr << "nixium: no text in " << path << "\n";
    if (text || isSecret(before)) set[key] = value;
  }
  return result;
}

// Those that are no longer declared go, also when they were changed since
void removeSecrets(json& value, const json& known, const json& declared) {
  if (!value.is_object()) return;
  for (const auto& [key, secret] : known.items()) {
    const json now = declared.is_object() ? declared.value(key, json::object()) : json::object();
    if (!value.contains(key)) continue;
    if (!isSecret(secret))
      removeSecrets(value[key], secret, now);
    else if (!isSecret(now))
      value.erase(key);
  }
}

// The notes have the secrets in the database, and which other values are from here. They go into
// place with it, so a kill cannot part them. `previous` has the values from before there were notes
// of them
Data changed(const Data& data, const json& changes, const fs::path& database,
             const fs::path& work) {
  const json& declared = changes.at("declared");
  json previous = changes.at("previous");
  json known = json::object(), set = json::object(), own;
  const json notes = json::parse(contents(work / kNotes), nullptr, false);
  if (belongTo(notes, database)) {
    known = notes.value("secrets", known);
    own = notes.value("values", own);
  }
  if (!known.is_object()) known = json::object();
  if (own.is_object()) previous = own;
  const json wanted = withSecrets(declared, known, set);

  std::set<std::string> keys;
  for (const json& values : {previous, declared, known})
    for (const auto& [key, _] : values.items()) keys.insert(key);

  json before = json::object();
  for (const auto& key : keys)
    if (data.contains(key)) before[key] = json::parse(data.at(key));

  json after = before;
  removeSecrets(after, known, declared);
  removeStale(after, previous, declared);
  const json next = ownPart(after, previous, declared);
  merge(after, wanted, "");

  Data result = data;
  for (const auto& key : keys) {
    if (!after.contains(key))
      result.erase(key);
    else if (!before.contains(key) || before[key] != after[key])
      result[key] = after[key].dump();
  }
  if (set.empty() && next.empty() && known.empty()) {
    fs::remove(work / kNotes);
  } else if (result != data || set != known || next != own) {
    std::ofstream file(work / kNotes);
    file << json({{"identity", identityOf(work)}, {"secrets", set}, {"values", next}}) << std::flush;
    if (!file) throw std::runtime_error("cannot write the notes");
  }
  return result;
}

int main(int argc, char** argv) {
  return run(argc, argv, leveldb::BytewiseComparator(), changed);
}
