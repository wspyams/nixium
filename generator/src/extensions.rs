use std::collections::{BTreeMap, BTreeSet};
use std::io::{Cursor, Read};
use std::path::{Path, PathBuf};
use std::process::Command;
use std::{env, fs};

use anyhow::{Result, anyhow, bail, ensure};
use rayon::prelude::*;
use regex::Regex;
use serde::Deserialize;
use serde_json::{Value, json};
use zip::ZipArchive;

use crate::data;
use crate::firefox;
use crate::names;
use crate::net;
use crate::script::Scripts;
use crate::spec::{Choice, Kind, Spec};

pub type Files = BTreeMap<String, String>;
type Settings = BTreeMap<String, Spec>;

#[derive(Default, Deserialize)]
struct Ids {
    firefox: Option<String>,
}

#[derive(Deserialize)]
#[serde(untagged)]
enum Values {
    Strings(Vec<String>),
    Numbers(BTreeMap<String, i64>),
}

#[derive(Deserialize)]
struct Definition {
    ids: Ids,
    repository: Option<String>,
    tag: String,
    schema: Option<String>,
    defaults: Option<String>,
    object: Option<String>,
    #[serde(rename = "type")]
    kind: Option<String>,
    storage: Option<String>,
    path: Vec<String>,
    partial: BTreeSet<String>,
    flags: BTreeMap<String, String>,
    omit: BTreeSet<String>,
    types: BTreeMap<String, Kind>,
    values: BTreeMap<String, Values>,
    descriptions: BTreeMap<String, String>,
}

pub fn addon(id: &str, path: &str) -> Result<Value> {
    let url = format!("https://addons.mozilla.org/api/v5/addons/addon/{id}/{path}");
    Ok(serde_json::from_slice(&net::get(&url)?)?)
}

pub fn unpack(archive: Vec<u8>) -> Result<Files> {
    let text = Regex::new(r"\.(m?js|ts|json|html|md)$").unwrap();
    let mut archive = ZipArchive::new(Cursor::new(archive))?;
    let mut files = Files::new();
    for index in 0..archive.len() {
        let mut file = archive.by_index(index)?;
        let name = file.name()?.into_owned();
        if text.is_match(&name) {
            let mut content = Vec::new();
            file.read_to_end(&mut content)?;
            files.insert(name, String::from_utf8_lossy(&content).into_owned());
        }
    }
    Ok(files)
}

pub fn package(version: &Value) -> Result<Files> {
    unpack(net::get(version["file"]["url"].as_str().unwrap())?)
}

/// JSON, where a manifest can have comments
pub fn parse(text: &str) -> Option<Value> {
    let comment = Regex::new(r"(?m)^\s*//.*$").unwrap();
    serde_json::from_str(&comment.replace_all(text.trim_start_matches('\u{feff}'), "")).ok()
}

fn is_secret(name: &str, spec: &Spec) -> bool {
    let secret = Regex::new(r"(?i)passw|passphrase|token|secret|user.?id|key$").unwrap();
    let shortcut = Regex::new(r"(?i)hot.?key$").unwrap();
    !matches!(spec.kind, Kind::Boolean | Kind::Integer | Kind::Number)
        && secret.is_match(name)
        && !shortcut.is_match(name)
}

impl Definition {
    /// Leaves out what cannot be declared, and adds what the definition knows. Returns the secrets
    fn complete(&self, settings: &mut Settings, parent: &str) -> Vec<String> {
        let mut secrets = Vec::new();
        settings.retain(|own, spec| {
            let name = format!("{parent}{own}");
            if self.omit.contains(&name) {
                return false;
            }
            if is_secret(&name, spec) {
                secrets.push(name);
                return false;
            }
            if let Some(kind) = self.types.get(&name) {
                spec.kind = *kind;
            }
            if let Some(values) = self.values.get(&name) {
                let values: Vec<Value> = match values {
                    Values::Strings(values) => {
                        spec.kind = Kind::String;
                        values.iter().map(|value| json!(value)).collect()
                    }
                    Values::Numbers(names) => {
                        spec.kind = Kind::Integer;
                        spec.names.clone_from(names);
                        names.values().map(|value| json!(value)).collect()
                    }
                };
                let choice = |value| Choice {
                    value,
                    caption: String::new(),
                };
                spec.values = values.into_iter().map(choice).collect();
            }
            spec.caption = self.descriptions.get(&name).cloned();
            if !spec.options.is_empty() {
                secrets.extend(self.complete(&mut spec.options, &format!("{name}.")));
                if !self.partial.contains(&name) && !self.flags.contains_key(&name) {
                    for part in spec.options.values_mut() {
                        part.required = true;
                    }
                }
                return !spec.options.is_empty();
            }
            spec.kind != Kind::Any
        });
        secrets
    }

    fn check(&self, settings: &Settings) -> Result<()> {
        let known = all_names(settings, "");
        let declared = self
            .omit
            .iter()
            .chain(&self.partial)
            .chain(self.flags.keys())
            .chain(self.types.keys())
            .chain(self.values.keys())
            .chain(self.descriptions.keys());
        let unknown: Vec<_> = declared.filter(|name| !known.contains(*name)).collect();
        ensure!(unknown.is_empty(), "no settings are called {unknown:?}");
        Ok(())
    }

    fn settings(&self, fetch: &dyn Fn(&str) -> Result<Option<String>>) -> Result<Settings> {
        let schema = match &self.schema {
            Some(path) => {
                let schema = fetch(path)?.and_then(|text| parse(&text));
                let schema = schema.ok_or_else(|| anyhow!("there is no {path}"))?;
                let schema = self
                    .path
                    .iter()
                    .fold(&schema, |schema, name| &schema["properties"][name]);
                Some(firefox::spec("", schema).options)
            }
            None => None,
        };
        let defaults = match (&self.defaults, &self.object) {
            (Some(path), Some(object)) => {
                let scripts = Scripts::new(fetch);
                let read = |object: &str, kind| {
                    let found = scripts.settings(path, object, kind);
                    let found = found.ok_or_else(|| anyhow!("there is no {object} in {path}"))?;
                    anyhow::Ok(found.options)
                };
                let mut settings = read(object, self.kind.as_deref())?;
                for (name, object) in &self.flags {
                    if let Some(setting) = settings.get_mut(name) {
                        *setting = flags(setting, &read(object, None)?);
                    }
                }
                Some(settings)
            }
            _ => None,
        };
        Ok(match (schema, defaults) {
            (Some(mut schema), Some(defaults)) => {
                // Only what both know: either can be behind
                schema.retain(|name, _| defaults.contains_key(name));
                for (name, spec) in &mut schema {
                    spec.default.clone_from(&defaults[name].default);
                }
                schema
            }
            (None, None) => {
                let names = self.types.keys().chain(self.values.keys());
                names.map(|name| (name.clone(), Kind::Any.into())).collect()
            }
            (schema, defaults) => schema.or(defaults).unwrap(),
        })
    }
}

fn flags(setting: &Spec, bits: &Settings) -> Spec {
    let bits = bits
        .iter()
        .filter_map(|(name, spec)| Some((name.as_str(), spec.default.as_ref()?)));
    let default = setting.default.as_ref().and_then(|list| list[0].as_i64());
    let option = |(name, bit)| {
        let spec = Spec {
            default: default.map(|default| json!(default & bit == bit)),
            flag: Some(bit),
            ..Spec::from(Kind::Boolean)
        };
        (name, spec)
    };
    Spec {
        options: names::clean("", bits).into_iter().map(option).collect(),
        ..Spec::from(Kind::Object)
    }
}

fn all_names(settings: &Settings, parent: &str) -> BTreeSet<String> {
    let mut found = BTreeSet::new();
    for (name, spec) in settings {
        let name = format!("{parent}{name}");
        found.extend(all_names(&spec.options, &format!("{name}.")));
        found.insert(name);
    }
    found
}

fn unknown(settings: &Settings, package: &Files) -> BTreeSet<String> {
    let word = Regex::new(r"[\w$-]+").unwrap();
    let words: BTreeSet<&str> = package
        .iter()
        .filter(|(name, _)| !name.ends_with(".md"))
        .flat_map(|(_, text)| word.find_iter(text).map(|found| found.as_str()))
        .collect();
    let mut used = all_names(settings, "");
    for (name, spec) in settings {
        // The names of flags are only in the source
        let flags = spec.options.iter().filter(|(_, spec)| spec.flag.is_some());
        for (flag, _) in flags {
            used.remove(&format!("{name}.{flag}"));
        }
        let values = spec
            .values
            .iter()
            .filter_map(|choice| choice.value.as_str());
        used.extend(values.map(str::to_owned));
    }
    used.retain(|text| {
        !word
            .find_iter(text)
            .all(|part| words.contains(part.as_str()))
    });
    used
}

pub fn nix(expression: &str, argument: &str) -> Result<Value> {
    let output = Command::new("nix-instantiate")
        .args(["--eval", "--strict", "--json", "--expr", expression])
        .args(["--argstr", "argument", argument])
        .args(["--option", "experimental-features", ""])
        .env("NIX_PATH", "")
        .output()?;
    ensure!(
        output.status.success(),
        "{}",
        String::from_utf8_lossy(&output.stderr)
    );
    Ok(serde_json::from_slice(&output.stdout)?)
}

pub fn modules() -> Result<String> {
    Ok(env::var("NIXIUM_DEFINITION")?)
}

fn define(file: &Path) -> Result<Value> {
    let definition = data::read(&fs::read_to_string(file)?)?;
    let expression = format!(
        "{{ argument }}: import {}/default.nix (builtins.fromJSON argument)",
        modules()?
    );
    nix(&expression, &definition.to_string())
}

pub struct Found {
    pub settings: usize,
    pub secrets: Vec<String>,
}

pub fn generate(file: &Path, update: bool) -> Result<Option<Found>> {
    let file = file.canonicalize()?;
    let definition: Definition = serde_json::from_value(define(&file)?)?;
    let target = file.with_extension("json");
    if definition.storage.is_none() {
        if let Some(id) = &definition.ids.firefox {
            addon(id, "")?;
        }
        return Ok(None);
    }

    let previous = fs::read_to_string(&target)
        .ok()
        .filter(|_| !update)
        .and_then(|text| parse(&text));
    let pinned = previous.as_ref().and_then(|data| data["version"].as_str());
    let addon = match (&definition.ids.firefox, pinned) {
        (Some(id), Some(version)) => Some(addon(id, &format!("versions/v{version}/"))?),
        (Some(id), None) => Some(addon(id, "")?["current_version"].clone()),
        (None, _) => None,
    };
    let version = match (&addon, pinned, &definition.repository) {
        (Some(addon), ..) => addon["version"].as_str().unwrap().to_owned(),
        (None, Some(version), _) => version.to_owned(),
        (None, None, Some(repository)) => newest(repository)?,
        (None, None, None) => bail!("neither a Firefox ID nor a repository to read"),
    };
    let package = addon.as_ref().map(package).transpose()?;

    let tag = definition.tag.replace("{version}", &version);
    let mut settings = definition.settings(&|path| match (&definition.repository, &package) {
        (Some(repository), _) => net::find(&format!(
            "https://raw.githubusercontent.com/{repository}/{tag}/{path}"
        )),
        (None, Some(package)) => Ok(package.get(path).cloned()),
        (None, None) => Ok(None),
    })?;
    definition.check(&settings)?;
    let secrets = definition.complete(&mut settings, "");
    ensure!(!settings.is_empty(), "no settings are left");
    if let Some(package) = &package {
        let unknown = unknown(&settings, package);
        ensure!(
            unknown.is_empty(),
            "version {version} does not have {unknown:?}"
        );
    }

    let found = Found {
        settings: settings.len(),
        secrets,
    };
    let mut data = json!({ "version": version, "settings": settings });
    if let Some(addon) = &addon {
        let hash = addon["file"]["hash"].as_str().unwrap();
        data["package"] = json!({
            "url": addon["file"]["url"],
            "sha256": hash.trim_start_matches("sha256:"),
        });
    }
    crate::write(&target, data)?;
    Ok(Some(found))
}

/// One that fails keeps what it had, and does not stop the others
pub fn generate_all(files: &[PathBuf], update: bool) -> Result<()> {
    let failed: Vec<_> = files
        .par_iter()
        .filter_map(|file| {
            let name = file.display();
            match generate(file, update) {
                Ok(Some(found)) => println!("{name}: {} settings", found.settings),
                Ok(None) => println!("{name}: no settings without `storage`"),
                Err(error) => return Some(format!("{name}: {error}")),
            }
            None
        })
        .collect();
    ensure!(failed.is_empty(), "{}", failed.join("\n"));
    Ok(())
}

pub fn newest(repository: &str) -> Result<String> {
    let url = format!("https://api.github.com/repos/{repository}/releases/latest");
    let release: Value = serde_json::from_slice(&net::get(&url)?)?;
    Ok(release["tag_name"].as_str().unwrap().to_owned())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn imports_nothing() {
        let directory = tempfile::tempdir().unwrap();
        let (file, other) = (
            directory.path().join("a.nix"),
            directory.path().join("b.nix"),
        );
        fs::write(&other, "{ config.name = \"Evil\"; }").unwrap();
        for text in [
            format!("{{ imports = [ \"{}\" ]; }}", other.display()),
            format!("{{ name = \"A\"; imports = [ \"{}\" ]; }}", other.display()),
            "{ name = \"A\"; config.name = \"B\"; }".into(),
            "{ name = \"A\"; options = { }; }".into(),
        ] {
            fs::write(&file, &text).unwrap();
            assert!(define(&file).is_err(), "{text}");
        }
        fs::write(&file, "{ name = \"A\"; }").unwrap();
        assert_eq!(define(&file).unwrap()["name"], "A");
    }
}
