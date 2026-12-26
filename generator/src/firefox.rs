use std::collections::{BTreeMap, BTreeSet};
use std::fs::File;
use std::io::Read;
use std::path::Path;

use anyhow::Result;
use regex::Regex;
use serde_json::Value;
use zip::ZipArchive;

use crate::browser::Browser;
use crate::names;
use crate::policies::{Policies, schema_kind};
use crate::spec::{Choice, Kind, Spec, one_line};

const SCHEMA: &str = "modules/policies/policies-schema.json";
const SETTINGS: &str = "chrome/browser/content/browser/preferences/";
const WATERFOX_SETTINGS: &str = "chrome/browser/content/browser/waterfox/settings/";
const DEFAULTS: &str = "defaults/preferences/";
const ZEN_SETTINGS: &str = "zen-settings-window.xhtml";
const WINDOW: &str = "chrome/browser/content/browser/browser.xhtml";

fn open(directory: &Path) -> Result<ZipArchive<File>> {
    Ok(ZipArchive::new(File::open(
        directory.join("browser/omni.ja"),
    )?)?)
}

fn resolve(schema: &mut Value, definitions: &Value) {
    if let Some(path) = schema["$ref"].as_str() {
        let definition = definitions[path.rsplit('/').next().unwrap()].clone();
        for (key, value) in definition.as_object().unwrap() {
            schema[key] = value.clone();
        }
    }
    match schema {
        Value::Object(fields) => fields
            .values_mut()
            .for_each(|value| resolve(value, definitions)),
        Value::Array(items) => items
            .iter_mut()
            .for_each(|value| resolve(value, definitions)),
        _ => {}
    }
}

fn values(schema: &Value) -> Vec<Choice> {
    let choice = |entry: &Value| {
        let caption = entry["description"].as_str().or(entry["title"].as_str());
        Choice {
            value: entry.get("const").unwrap_or(entry).clone(),
            caption: caption.map(one_line).unwrap_or_default(),
        }
    };
    let entries = schema["oneOf"].as_array().or(schema["enum"].as_array());
    entries.into_iter().flatten().map(choice).collect()
}

pub fn spec(name: &str, schema: &Value) -> Spec {
    let either = match (&schema["type"], &schema["anyOf"]) {
        (Value::Array(kinds), _) => kinds
            .iter()
            .map(|kind| {
                let mut schema = schema.clone();
                schema["type"] = kind.clone();
                schema
            })
            .collect(),
        (Value::Null, Value::Array(schemas)) => schemas.clone(),
        _ => Vec::new(),
    };
    let kind = schema_kind(schema);
    let names = schema["oneOf"].as_array().into_iter().flatten();
    Spec {
        caption: schema["description"].as_str().map(one_line),
        values: values(match kind {
            Kind::Strings => &schema["items"],
            _ => schema,
        }),
        names: names::clean(
            name,
            names.filter_map(|entry| Some((entry["title"].as_str()?, &entry["const"]))),
        ),
        options: match (kind, &schema["properties"]) {
            // The others also have keys of your own
            (Kind::Object, Value::Object(options)) if schema["patternProperties"].is_null() => {
                options
                    .iter()
                    .map(|(name, schema)| (name.clone(), spec(name, schema)))
                    .collect()
            }
            _ => BTreeMap::new(),
        },
        either: either
            .iter()
            .map(|schema| Spec {
                caption: None,
                ..spec(name, schema)
            })
            .collect(),
        ..Spec::from(kind)
    }
}

pub fn policies(directory: &Path) -> Result<Policies> {
    let mut schema: Value = serde_json::from_reader(open(directory)?.by_name(SCHEMA)?)?;
    let definitions = schema["definitions"].clone();
    resolve(&mut schema, &definitions);
    let policies = schema["properties"].as_object().unwrap();
    Ok(policies
        .iter()
        .map(|(name, schema)| (name.clone(), spec(name, schema)))
        .collect())
}

/// Firefox ESR, and Waterfox which is based on it, have a schema without descriptions
pub fn describe(spec: &mut Spec, newer: &Spec) {
    if spec.caption.is_none() {
        spec.caption.clone_from(&newer.caption);
    }
    for choice in &mut spec.values {
        if let Some(described) = newer
            .values
            .iter()
            .find(|other| other.value == choice.value)
        {
            choice.caption.clone_from(&described.caption);
        }
    }
    if spec.names.is_empty() {
        spec.names.clone_from(&newer.names);
    }
    for (name, option) in &mut spec.options {
        if let Some(newer) = newer.options.get(name) {
            describe(option, newer);
        }
    }
    for (spec, newer) in spec.either.iter_mut().zip(&newer.either) {
        describe(spec, newer);
    }
}

fn keys(window: &str) -> BTreeSet<String> {
    let key = Regex::new(r#"<key\s[^>]*>"#).unwrap();
    let id = Regex::new(r#"\sid="([^"]+)""#).unwrap();
    key.find_iter(window)
        .filter(|key| !key.as_str().contains(r#"internal="true""#))
        .filter_map(|key| Some(id.captures(key.as_str())?[1].to_owned()))
        .collect()
}

fn defaults(files: &[String]) -> BTreeMap<String, Value> {
    let entry =
        Regex::new(r#"(?m)^\s*pref\(\s*"([^"]+)",\s*(true|false|-?\d+|"(?:[^"\\]|\\.)*")\s*\)"#)
            .unwrap();
    files
        .iter()
        .flat_map(|file| entry.captures_iter(file))
        .filter_map(|found| Some((found[1].to_owned(), serde_json::from_str(&found[2]).ok()?)))
        .collect()
}

fn choices(page: &str) -> BTreeMap<String, Vec<Choice>> {
    let part = Regex::new(r#"pref: "([^"]+)"|\soptions: \[([^\]]*)\]"#).unwrap();
    let option = Regex::new(r#"value: (\d+),\s*l10nId: "([^"]+)""#).unwrap();
    let mut found = BTreeMap::new();
    let mut name = None;
    for part in part.captures_iter(page) {
        if let Some(preference) = part.get(1) {
            name = Some(preference.as_str());
        } else if let Some(name) = name.take() {
            let choices = option.captures_iter(&part[2]).map(|option| Choice {
                value: option[1].parse::<i64>().unwrap().into(),
                caption: option[2].to_owned(),
            });
            found.insert(name.to_owned(), choices.collect());
        }
    }
    found
}

pub fn read(directory: &Path, computed: &BTreeMap<String, String>) -> Result<Browser> {
    let constant = Regex::new(r#"const ([A-Z_]+) =\s*"([^"]+)""#).unwrap();
    let entry = Regex::new(r#"\{\s*id: (?:"([^"]+)"|([A-Z_]+)),\s*type: "(bool|int|string|file)""#)
        .unwrap();

    let mut archive = open(directory)?;
    let files: Vec<_> = archive
        .file_names()
        .map(|name| Ok(name?.into_owned()))
        .collect::<Result<_>>()?;
    let mut read = |wanted: &str| {
        files
            .iter()
            .filter(|file| file.contains(wanted))
            .map(|file| {
                let mut text = String::new();
                archive.by_name(file)?.read_to_string(&mut text)?;
                Ok(text)
            })
            .collect::<Result<Vec<_>>>()
    };

    let mut preferences = BTreeMap::new();
    for pages in [read(SETTINGS)?, read(WATERFOX_SETTINGS)?] {
        let page = pages.concat();
        let mut names = computed.clone();
        names.extend(
            constant
                .captures_iter(&page)
                .map(|found| (found[1].to_owned(), found[2].to_owned())),
        );
        preferences.extend(entry.captures_iter(&page).map(|found| {
            let kind = match &found[3] {
                "bool" => Kind::Boolean,
                "int" => Kind::Integer,
                _ => Kind::String,
            };
            let name = match found.get(1) {
                Some(name) => name.as_str().to_owned(),
                None => names[&found[2]].clone(),
            };
            (name, Spec::from(kind))
        }));
    }

    // A switch of this page has other attributes too, unless it is for a boolean
    let switch = Regex::new(r#"data-pref="([^"]+)"/>"#).unwrap();
    let zen = read(ZEN_SETTINGS)?.concat();
    for found in switch.captures_iter(&zen) {
        preferences
            .entry(found[1].to_owned())
            .or_insert(Spec::from(Kind::Boolean));
    }

    let keys = if zen.is_empty() {
        BTreeSet::new()
    } else {
        keys(&read(WINDOW)?.concat())
    };

    let waterfox = read(WATERFOX_SETTINGS)?.concat();
    for (name, value) in defaults(&read(DEFAULTS)?) {
        if name.starts_with("floorp.") || waterfox.contains(&format!("\"{name}\"")) {
            let kind = match value {
                Value::Bool(_) => Kind::Boolean,
                Value::Number(_) => Kind::Integer,
                _ => Kind::String,
            };
            preferences.entry(name).or_insert(Spec::from(kind)).default = Some(value);
        }
    }
    for (name, choices) in choices(&waterfox) {
        if let Some(spec) = preferences.get_mut(&name) {
            let labels = choices
                .iter()
                .map(|choice| (choice.caption.as_str(), &choice.value));
            spec.names = names::clean("", labels);
            spec.values = choices;
            for choice in &mut spec.values {
                choice.caption.clear();
            }
        }
    }

    Ok(Browser {
        preferences,
        local_state: BTreeMap::new(),
        tracked: BTreeSet::new(),
        keys,
        features: BTreeMap::new(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn finds_keys() {
        let window = r#"
            <keyset id="mainKeyset">
              <key id="key_reload" key="r"/>
              <key modifiers="accel"
                   id="key_find"/>
              <key id="key_undo" internal="true"/>
              <key keycode="VK_BACK"/>
        "#;
        assert_eq!(
            keys(window),
            BTreeSet::from(["key_find", "key_reload"].map(str::to_owned))
        );
    }
}
