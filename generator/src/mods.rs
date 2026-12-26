use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::Path;
use std::process::Command;

use anyhow::{Result, ensure};
use regex::Regex;
use serde::{Deserialize, Serialize};
use serde_json::Value;
use tempfile::TempDir;

use crate::index::plain;
use crate::net;
use crate::spec::Kind;

const REPOSITORY: &str = "zen-browser/theme-store";

/// What the module needs to know. The texts of the authors are under a license of their own
#[derive(Clone, Debug, Deserialize, PartialEq, Serialize)]
pub struct Preference {
    #[serde(rename = "type")]
    kind: Kind,
    #[serde(skip_serializing_if = "Option::is_none")]
    default: Option<Value>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    values: Vec<String>,
}

#[derive(Clone, Debug, Deserialize, PartialEq, Serialize)]
struct Files {
    commit: String,
    files: BTreeMap<String, String>,
    #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
    preferences: BTreeMap<String, Preference>,
    version: String,
}

#[derive(Clone, Debug, Deserialize, PartialEq, Serialize)]
pub struct Mod {
    id: String,
    name: String,
    /// Without it, the store does not have the mod anymore. Its key stays, so that no other gets it
    #[serde(flatten)]
    files: Option<Files>,
}

pub type Mods = BTreeMap<String, Mod>;

#[derive(Deserialize)]
struct Theme {
    name: String,
    version: String,
}

pub fn read(file: &Path) -> Result<Mods> {
    if !file.exists() {
        return Ok(Mods::new());
    }
    let mut content: Value = serde_json::from_str(&fs::read_to_string(file)?)?;
    Ok(serde_json::from_value(content["mods"].take())?)
}

struct Store(TempDir);

impl Store {
    fn open() -> Result<Self> {
        let store = Self(tempfile::tempdir()?);
        let url = format!("https://github.com/{REPOSITORY}");
        store.git(&["clone", "--quiet", "--bare", "--single-branch", &url, "."])?;
        Ok(store)
    }

    fn git(&self, arguments: &[&str]) -> Result<Vec<u8>> {
        net::output(
            Command::new("git")
                .current_dir(self.0.path())
                .args(arguments),
        )
    }

    fn lines(&self, arguments: &[&str]) -> Result<Vec<String>> {
        let text = String::from_utf8(self.git(arguments)?)?;
        Ok(text.lines().map(str::to_owned).collect())
    }

    fn ids(&self) -> Result<Vec<String>> {
        let id = Regex::new("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$").unwrap();
        let names = self.lines(&["ls-tree", "--name-only", "HEAD:themes"])?;
        Ok(names.into_iter().filter(|name| id.is_match(name)).collect())
    }

    fn files(&self, id: &str, commit: &str, version: String) -> Result<Files> {
        let tree = format!("{commit}:themes/{id}");
        let names = self.lines(&["ls-tree", "--name-only", &tree])?;
        let mut files = BTreeMap::new();
        let mut preferences = BTreeMap::new();
        for name in ["chrome.css", "preferences.json"] {
            if name != "chrome.css" && !names.iter().any(|other| other == name) {
                continue;
            }
            let content = self.git(&["show", &format!("{tree}/{name}")])?;
            if name == "preferences.json" {
                preferences = self::preferences(&serde_json::from_slice(&content)?)?;
            }
            let file = self.0.path().join("content");
            fs::write(&file, content)?;
            let hash = net::output(
                Command::new("nix-hash")
                    .args(["--type", "sha256", "--flat", "--sri"])
                    .arg(&file),
            )?;
            files.insert(name.to_owned(), String::from_utf8(hash)?.trim().to_owned());
        }
        Ok(Files {
            commit: commit.to_owned(),
            files,
            preferences,
            version,
        })
    }

    fn newest(&self, id: &str) -> Result<Mod> {
        let theme = self.git(&["show", &format!("HEAD:themes/{id}/theme.json")])?;
        let Theme { name, version } = serde_json::from_slice(&theme)?;
        // Both get into a pull request
        ensure!(
            !name.is_empty() && plain(&name) == name && plain(&version) == version,
            "{name:?} {version:?} has unusual characters"
        );
        let paths = ["chrome.css", "preferences.json"].map(|file| format!("themes/{id}/{file}"));
        let mut log = vec!["log", "--max-count=1", "--format=%H", "HEAD", "--"];
        log.extend(paths.iter().map(String::as_str));
        let commit = self.lines(&log)?.concat();
        Ok(Mod {
            id: id.to_owned(),
            name,
            files: Some(self.files(id, &commit, version)?),
        })
    }
}

/// What Zen makes of `preferences.json` on Linux, the only system where nixium has it
fn preferences(content: &Value) -> Result<BTreeMap<String, Preference>> {
    let property = Regex::new("^[A-Za-z0-9._-]+$").unwrap();
    let text = |value: &Value| match value {
        Value::String(text) => text.clone(),
        value => value.to_string(),
    };
    let mut found = BTreeMap::new();
    for entry in &Vec::<Value>::deserialize(content)? {
        let disabled = entry["disabledOn"].as_array().into_iter().flatten();
        if disabled.into_iter().any(|system| system == "linux") {
            continue;
        }
        let name = entry["property"].as_str().unwrap_or_default();
        ensure!(property.is_match(name), "{name:?} is no preference");
        let default = entry.get("defaultValue").filter(|value| !value.is_null());
        let kind = match entry["type"].as_str() {
            Some("checkbox") => Kind::Boolean,
            Some("dropdown" | "string") => Kind::String,
            kind => anyhow::bail!("{name}: {kind:?} is no type"),
        };
        let options = entry["options"].as_array().into_iter().flatten();
        let preference = Preference {
            kind,
            default: default.map(|value| match (kind, value) {
                // Zen takes every text for on, also "false"
                (Kind::Boolean, Value::String(text)) => (!text.is_empty()).into(),
                (Kind::Boolean, value) => value.clone(),
                (_, value) => text(value).into(),
            }),
            values: options.map(|option| text(&option["value"])).collect(),
        };
        found.insert(name.to_owned(), preference);
    }
    Ok(found)
}

/// Each ID keeps its key, whatever the name is by now
fn merge(old: &Mods, found: Vec<Mod>) -> Mods {
    let separator = Regex::new("[^a-z0-9]+").unwrap();
    let ids: BTreeSet<_> = found.iter().map(|found| found.id.clone()).collect();
    let mut mods = old.clone();
    for gone in mods.values_mut().filter(|known| !ids.contains(&known.id)) {
        gone.files = None;
    }
    for new in found {
        let known = mods.iter().find(|(_, known)| known.id == new.id);
        let key = known.map(|(key, _)| key.clone()).unwrap_or_else(|| {
            let name = new.name.to_lowercase();
            let key = separator
                .replace_all(&name, "-")
                .trim_matches('-')
                .to_owned();
            match key.is_empty() || mods.contains_key(&key) {
                true => format!("{key}-{}", &new.id[..8]),
                false => key,
            }
        });
        mods.insert(key, new);
    }
    mods
}

pub fn update(old: &Mods) -> Result<Mods> {
    let store = Store::open()?;
    let mut found = Vec::new();
    for id in store.ids()? {
        match store.newest(&id) {
            Ok(new) => found.push(new),
            Err(error) => {
                println!("{id}: {error}");
                found.extend(old.values().find(|known| known.id == id).cloned());
            }
        }
    }
    ensure!(!found.is_empty(), "the store has no mods");
    Ok(merge(old, found))
}

/// Compares every mod with the store at its commit, and the IDs with those before a change. GitHub
/// also gives commits of forks for the address of a repository, so each has to be in its history
pub fn check(before: &Path, file: &Path) -> Result<()> {
    let old = read(&before.join(file))?;
    let new = read(file)?;
    let mut problems = Vec::new();
    for (key, known) in &old {
        if new.get(key).is_none_or(|new| new.id != known.id) {
            problems.push(format!("{key:?} is gone or has another ID"));
        }
    }
    let store = Store::open()?;
    for (key, Mod { id, files, .. }) in &new {
        let Some(files) = files else { continue };
        let in_history = ["merge-base", "--is-ancestor", &files.commit, "HEAD"];
        let result = store
            .git(&in_history)
            .and_then(|_| store.files(id, &files.commit, files.version.clone()));
        if !result.is_ok_and(|same| same == *files) {
            problems.push(format!("{key:?} is not what the store has"));
        }
    }
    ensure!(problems.is_empty(), "{}", problems.join("\n"));
    Ok(())
}

#[cfg(test)]
mod tests {
    use serde_json::json;

    use super::*;

    fn entry(id: &str, name: &str) -> Mod {
        Mod {
            id: id.to_owned(),
            name: name.to_owned(),
            files: Some(Files {
                commit: "abc".to_owned(),
                files: BTreeMap::new(),
                preferences: BTreeMap::new(),
                version: "1".to_owned(),
            }),
        }
    }

    #[test]
    fn keeps_keys() {
        let old = merge(&Mods::new(), vec![entry("11111111-a", "Tab Size!")]);
        assert!(old.keys().eq(["tab-size"]));

        let found = vec![
            entry("11111111-a", "Renamed"),
            entry("22222222-b", "Tab size"),
        ];
        let new = merge(&old, found);
        assert_eq!(new["tab-size"].name, "Renamed");
        assert_eq!(new["tab-size-22222222"].id, "22222222-b");

        let after = merge(&new, vec![entry("33333333-c", "Tab size")]);
        assert_eq!(after["tab-size"].files, None);
        assert_eq!(after["tab-size-33333333"].id, "33333333-c");
    }

    #[test]
    fn reads_what_it_writes() {
        let mut gone = entry("1", "One");
        gone.files = None;
        for known in [gone, entry("2", "Two")] {
            let text = json!(known);
            assert_eq!(serde_json::from_value::<Mod>(text).unwrap(), known);
        }
    }

    #[test]
    fn reads_preferences_as_zen_does() {
        let found = preferences(&json!([
            { "property": "a", "type": "checkbox", "defaultValue": "false" },
            { "property": "b", "type": "dropdown", "defaultValue": 0, "options": [{ "value": 0, "label": "Text" }] },
            { "property": "c", "type": "string", "disabledOn": ["linux"] },
        ]));
        let expected = json!({
            "a": { "type": "boolean", "default": true },
            "b": { "type": "string", "default": "0", "values": ["0"] },
        });
        assert_eq!(json!(found.unwrap()), expected);
        assert!(preferences(&json!([{ "property": "a b", "type": "string" }])).is_err());
    }
}
