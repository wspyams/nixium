use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::Path;

use anyhow::Result;
use serde_json::Value;

use crate::browser::Browser;
use crate::names;
use crate::spec::{Choice, Kind, Spec};

fn spec(node: &Value) -> Spec {
    let mut default = node.get("default_linux").or(node.get("default")).cloned();
    let mut values = Vec::new();
    let kind = match node["type"].as_str().unwrap() {
        "boolean" => Kind::Boolean,
        "integer" => Kind::Integer,
        "double" => Kind::Number,
        "string" | "file_path" => Kind::String,
        "list" => Kind::List,
        "dictionary" => Kind::Object,
        "enum" => {
            let names = &node["enum_values"];
            values = names
                .as_object()
                .unwrap()
                .iter()
                .map(|(name, value)| Choice {
                    value: value.clone(),
                    caption: name.clone(),
                })
                .collect();
            values.sort_by_key(|choice| choice.value.as_i64());
            default = default.map(|name| names[name.as_str().unwrap()].clone());
            Kind::Integer
        }
        _ => Kind::Any,
    };
    let names = names::clean(
        "",
        values
            .iter()
            .map(|choice| (choice.caption.as_str(), &choice.value)),
    );
    Spec {
        names,
        default,
        values,
        ..Spec::from(kind)
    }
}

fn collect(tree: &Value, prefix: &str, found: &mut BTreeMap<String, Spec>) {
    for (key, node) in tree.as_object().unwrap() {
        let name = format!("{prefix}{key}");
        if node["type"].is_string() {
            found.insert(
                node["path"].as_str().map_or(name, str::to_owned),
                spec(node),
            );
        } else {
            collect(node, &format!("{name}."), found);
        }
    }
}

pub fn read(definitions: &Path) -> Result<Browser> {
    let tree: Value = serde_json::from_str(&fs::read_to_string(definitions)?)?;
    let (mut preferences, mut local_state) = (BTreeMap::new(), BTreeMap::new());
    collect(&tree["vivaldi"], "vivaldi.", &mut preferences);
    collect(&tree["chromium"], "", &mut preferences);
    collect(&tree["chromium_local"], "", &mut local_state);
    Ok(Browser {
        preferences,
        local_state,
        tracked: BTreeSet::new(),
        keys: BTreeSet::new(),
        features: BTreeMap::new(),
    })
}
