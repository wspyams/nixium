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

#include "storage.h"

#include <set>

Data changed(const Data& data, const json& changes, const fs::path&, const fs::path&) {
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

int main(int argc, char** argv) {
  return run(argc, argv, leveldb::BytewiseComparator(), changed);
}
