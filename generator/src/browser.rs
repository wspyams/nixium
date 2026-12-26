use std::collections::{BTreeMap, BTreeSet, HashSet};
use std::fs;
use std::path::{Path, PathBuf};

use anyhow::Result;
use serde::Deserialize;

use crate::features::{self, Feature};
use crate::firefox;
use crate::net;
use crate::preferences::{self, ALLOWLIST, BRAVE_ALLOWLIST};
use crate::spec::{Kind, Spec};
use crate::tree::Tree;
use crate::vivaldi;

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum Source {
    Chromium(String),
    Brave(String),
    Edge(String),
    Firefox(PathBuf),
    Floorp { directory: PathBuf, version: String },
    Helium(String),
    Ungoogled(String),
    Vivaldi(PathBuf),
}

impl Source {
    pub fn templates<'a>(&self, name: &'a str) -> Vec<&'a str> {
        match self {
            Source::Brave(_) => vec!["chromium", "brave"],
            Source::Edge(_) => vec!["edge"],
            Source::Firefox(_) | Source::Floorp { .. } => vec![name],
            _ => vec!["chromium"],
        }
    }
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Overrides {
    local_state: HashSet<String>,
    extra: BTreeMap<String, BTreeMap<String, Kind>>,
    floorp: BTreeMap<String, Vec<features::Source>>,
    /// Names that are computed or that the parser cannot find
    names: BTreeMap<String, String>,
    /// Types that the settings page gives differently from what is stored
    types: BTreeMap<String, Kind>,
    pub values: BTreeMap<String, BTreeMap<String, i64>>,
    disabled_flags: BTreeMap<String, HashSet<String>>,
}

pub struct Browser {
    pub preferences: BTreeMap<String, Spec>,
    pub local_state: BTreeMap<String, Spec>,
    pub tracked: BTreeSet<String>,
    pub keys: BTreeSet<String>,
    pub features: BTreeMap<String, Feature>,
}

fn patched(directory: &Path, overlay: Option<PathBuf>) -> Result<Tree> {
    Ok(Tree {
        chromium: fs::read_to_string(directory.join("chromium_version.txt"))?
            .trim()
            .to_owned(),
        brave: None,
        patches: Some(directory.join("patches")),
        overlay,
    })
}

fn brave_chromium(version: &str) -> Result<String> {
    let url = format!("https://raw.githubusercontent.com/brave/brave-core/v{version}/package.json");
    let package: serde_json::Value = serde_json::from_slice(&net::get(&url)?)?;
    Ok(package["config"]["projects"]["chrome"]["tag"]
        .as_str()
        .unwrap()
        .to_owned())
}

pub fn read(name: &str, source: &Source, overrides: &Overrides) -> Result<Browser> {
    let checkout = tempfile::tempdir()?;
    let plain = |chromium: String| Tree {
        chromium,
        brave: None,
        patches: None,
        overlay: None,
    };
    let mut allowlists = vec![ALLOWLIST];
    let tree = match source {
        Source::Firefox(directory) | Source::Floorp { directory, .. } => {
            let mut browser = firefox::read(directory, &overrides.names)?;
            if let Source::Floorp { version, .. } = source {
                let tag = format!("v{version}");
                browser.features =
                    features::read("Floorp-Projects/Floorp", &tag, &overrides.floorp)?;
                let features = &browser.features;
                browser
                    .preferences
                    .retain(|name, _| !features.contains_key(name));
            }
            let extra = overrides.extra.get(name).into_iter().flatten();
            browser
                .preferences
                .extend(extra.map(|(name, kind)| (name.clone(), Spec::from(*kind))));
            return Ok(browser);
        }
        Source::Vivaldi(definitions) => return vivaldi::read(definitions),
        Source::Chromium(version) | Source::Edge(version) => plain(version.clone()),
        Source::Brave(version) => {
            allowlists.push(BRAVE_ALLOWLIST);
            Tree {
                brave: Some(version.clone()),
                ..plain(brave_chromium(version)?)
            }
        }
        Source::Helium(version) => {
            net::clone("imputnet/helium-linux", version, checkout.path())?;
            let directory = checkout.path().join("helium-chromium");
            patched(&directory, Some(directory.join("chromium")))?
        }
        Source::Ungoogled(tag) => {
            net::clone(
                "ungoogled-software/ungoogled-chromium",
                tag,
                checkout.path(),
            )?;
            patched(checkout.path(), None)?
        }
    };

    let disabled = overrides
        .disabled_flags
        .get(name)
        .cloned()
        .unwrap_or_default();
    let mut found = preferences::read(&tree, &allowlists, &disabled, &overrides.names)?;
    found
        .settings
        .extend(overrides.extra.get(name).cloned().unwrap_or_default());
    let (local_state, preferences) = found
        .settings
        .into_iter()
        .map(|(name, kind)| {
            let kind = overrides.types.get(&name).copied().unwrap_or(kind);
            (name, Spec::from(kind))
        })
        .partition(|(name, _)| overrides.local_state.contains(name));
    Ok(Browser {
        preferences,
        local_state,
        tracked: found.tracked,
        keys: BTreeSet::new(),
        features: BTreeMap::new(),
    })
}
