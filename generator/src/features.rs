use std::collections::BTreeMap;
use std::fs;

use anyhow::{Result, anyhow};
use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::net;
use crate::script::Scripts;
use crate::spec::{Kind, Spec};

#[derive(Clone, Deserialize)]
pub struct Source {
    file: String,
    object: String,
    /// The preference. If it ends with a dot, each setting has one of its own that starts like this
    preference: String,
    /// The preference that turns all of it on, instead of what is in the JSON
    enabled: Option<String>,
    #[serde(default)]
    omit: Vec<String>,
}

#[derive(Serialize)]
pub struct Feature {
    option: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    version: Option<Value>,
    #[serde(flatten)]
    spec: Spec,
}

impl Feature {
    fn new(option: String, spec: Spec) -> Self {
        Self {
            option,
            version: None,
            spec,
        }
    }
}

fn relax(spec: &mut Spec) {
    spec.required = false;
    spec.options.values_mut().for_each(relax);
}

fn complete(spec: &mut Spec) {
    spec.options.values_mut().for_each(complete);
    spec.items.as_deref_mut().into_iter().for_each(complete);
    if !spec.required {
        return;
    }
    let default = match spec.kind {
        Kind::Boolean => Some(false.into()),
        Kind::Object => spec
            .options
            .iter()
            .map(|(name, option)| Some((name.clone(), option.default.clone()?)))
            .collect(),
        _ => None,
    };
    if default.is_some() {
        spec.required = false;
        spec.default = default;
    }
}

pub fn read(
    repository: &str,
    tag: &str,
    sources: &BTreeMap<String, Vec<Source>>,
) -> Result<BTreeMap<String, Feature>> {
    let checkout = tempfile::tempdir()?;
    net::clone(repository, tag, checkout.path())?;
    let fetch = |path: &str| Ok(fs::read_to_string(checkout.path().join(path)).ok());
    let mut scripts = Scripts::new(&fetch);
    scripts.thorough = true;

    let mut features = BTreeMap::new();
    for (option, source) in sources
        .iter()
        .flat_map(|(option, sources)| sources.iter().map(move |source| (option, source)))
    {
        let mut spec = scripts
            .settings(&source.file, &source.object, None)
            .ok_or_else(|| anyhow!("there is no {} in {}", source.object, source.file))?;
        relax(&mut spec);
        spec.options.retain(|name, _| !source.omit.contains(name));
        for option in spec.options.values_mut() {
            option.items.as_deref_mut().into_iter().for_each(complete);
        }
        if let Some(name) = &source.enabled {
            spec.options.remove("enabled");
            let spec = Spec::from(Kind::Boolean);
            features.insert(
                name.clone(),
                Feature::new(format!("{option}.enabled"), spec),
            );
        }
        if source.preference.ends_with('.') {
            for (name, mut spec) in spec.options {
                if spec.kind == Kind::Number {
                    spec.kind = Kind::Integer;
                }
                let preference = format!("{}{name}", source.preference);
                features.insert(preference, Feature::new(format!("{option}.{name}"), spec));
            }
        } else {
            let version = spec.options.remove("schemaVersion");
            let feature = Feature {
                version: version.and_then(|version| version.default),
                ..Feature::new(option.clone(), spec)
            };
            features.insert(source.preference.clone(), feature);
        }
    }
    Ok(features)
}
