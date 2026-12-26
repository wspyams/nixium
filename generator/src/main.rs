mod browser;
mod cpp;
mod data;
mod draft;
mod extensions;
mod features;
mod firefox;
mod index;
mod mods;
mod names;
mod net;
mod policies;
mod preferences;
mod preprocess;
mod script;
mod spec;
mod tree;
mod vivaldi;
mod waterfox;

use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::{Path, PathBuf};

use anyhow::{Result, ensure};
use clap::Parser;
use rayon::prelude::*;
use serde_json::{Value, json};

use browser::{Overrides, Source};
use policies::Policies;

const OVERRIDES: &str = include_str!("../overrides.json");

#[derive(Parser)]
enum Args {
    /// Writes the options of the browsers
    Browsers {
        /// JSON file with the source of each browser
        sources: PathBuf,
        /// Directory to write
        #[arg(default_value = "data")]
        out: PathBuf,
    },
    /// Writes the version of Waterfox that is the newest, which `browsers` then reads
    Waterfox {
        /// File to write
        #[arg(default_value = "data/waterfox.json")]
        file: PathBuf,
    },
    /// Writes what the mods in the store of Zen are
    Mods {
        /// Only check them, against this repository before the change
        #[arg(long)]
        check: Option<PathBuf>,
        #[arg(default_value = "data/mods.json")]
        file: PathBuf,
    },
    /// Writes the settings of extensions
    Extensions {
        /// Use the newest versions instead of those read last
        #[arg(long)]
        update: bool,
        /// Definition files, whose settings are written next to them. For anything else, such as a
        /// repository at GitHub or a name at addons.mozilla.org, a definition is written first
        #[arg(required = true)]
        definitions: Vec<String>,
    },
    /// Adds names to `data/extensions.json`
    Add {
        /// Names or IDs at addons.mozilla.org
        #[arg(required = true)]
        extensions: Vec<String>,
    },
    /// Checks the names and IDs of extensions
    Check {
        /// The repository before the change
        before: PathBuf,
        /// Accept that names or IDs that were there changed
        #[arg(long)]
        allow_changes: bool,
    },
    /// Tries to write definitions of many extensions, and reports how that went
    Survey {
        /// Where to write them, with a `report.json`
        directory: PathBuf,
        /// Names or IDs at addons.mozilla.org, or repositories at GitHub
        #[arg(required = true)]
        extensions: Vec<String>,
    },
}

fn write(path: &Path, mut content: Value) -> Result<()> {
    content["_comment"] =
        json!("This file was generated with nixium-generate. Do not edit it manually.");
    let text = serde_json::to_string_pretty(&content)? + "\n";
    Ok(fs::write(path, text)?)
}

fn templates(sources: &BTreeMap<String, Source>) -> Result<BTreeMap<&str, Policies>> {
    let mut templates = BTreeMap::from([("chromium", policies::google()?)]);
    for (name, source) in sources {
        match source {
            Source::Brave(version) if !templates.contains_key("brave") => {
                templates.insert("brave", policies::brave(version)?);
            }
            Source::Edge(version) => {
                templates.insert("edge", policies::edge(version)?);
            }
            Source::Firefox(directory) | Source::Floorp { directory, .. } => {
                templates.insert(name, firefox::policies(directory)?);
            }
            _ => {}
        }
    }
    let newer = templates["firefox"].clone();
    for browser in ["firefox-esr", "waterfox"] {
        for (name, spec) in templates.get_mut(browser).unwrap() {
            if let Some(newer) = newer.get(name) {
                firefox::describe(spec, newer);
            }
        }
    }
    Ok(templates)
}

fn main() -> Result<()> {
    match Args::parse() {
        Args::Browsers { sources, out } => browsers(&sources, &out),
        Args::Waterfox { file } => write(&file, waterfox::newest()?),
        Args::Mods { check, file } => match check {
            Some(before) => mods::check(&before, &file),
            None => write(&file, json!({ "mods": mods::update(&mods::read(&file)?)? })),
        },
        Args::Extensions {
            update,
            definitions,
        } => {
            let files = definitions
                .iter()
                .map(|source| match source.ends_with(".nix") {
                    true => Ok(source.into()),
                    false => draft::write(source),
                })
                .collect::<Result<Vec<_>>>()?;
            extensions::generate_all(&files, update)
        }
        Args::Add { extensions } => index::add(&extensions),
        Args::Check {
            before,
            allow_changes,
        } => index::check(&before, allow_changes),
        Args::Survey {
            directory,
            extensions,
        } => draft::survey(&extensions, &directory),
    }
}

fn browsers(sources: &Path, out: &Path) -> Result<()> {
    let sources: BTreeMap<String, Source> = serde_json::from_str(&fs::read_to_string(sources)?)?;
    let overrides: Overrides = serde_json::from_str(OVERRIDES)?;

    let read = |(name, source): (&String, &Source)| {
        Ok((name.clone(), browser::read(name, source, &overrides)?))
    };
    let (templates, browsers) = rayon::join(
        || templates(&sources),
        || {
            sources
                .par_iter()
                .map(read)
                .collect::<Result<BTreeMap<_, _>>>()
        },
    );
    let (mut templates, mut browsers) = (templates?, browsers?);
    let policies = templates.values_mut().flatten();
    let settings = browsers.values_mut().flat_map(|browser| {
        browser
            .preferences
            .iter_mut()
            .chain(&mut browser.local_state)
    });
    for (name, spec) in policies.chain(settings) {
        names::correct(name, spec, &overrides.values);
    }

    for directory in ["browsers", "policies"] {
        fs::create_dir_all(out.join(directory))?;
    }
    for (vendor, policies) in &templates {
        println!("{vendor}: {} policies", policies.len());
        write(
            &out.join(format!("policies/{vendor}.json")),
            json!({ "policies": policies }),
        )?;
    }
    for (name, browser) in &browsers {
        ensure!(!browser.preferences.is_empty(), "no preferences for {name}");
        println!(
            "{name}: {} preferences, {} shared",
            browser.preferences.len(),
            browser.local_state.len()
        );
        let mut content = json!({
            "policies": sources[name].templates(name),
            "preferences": browser.preferences,
            "localState": browser.local_state,
        });
        if !browser.keys.is_empty() {
            content["keys"] = json!(browser.keys);
        }
        if !browser.features.is_empty() {
            content["features"] = json!(browser.features);
        }
        write(&out.join(format!("browsers/{name}.json")), content)?;
    }
    let tracked: BTreeSet<_> = browsers
        .values()
        .flat_map(|browser| &browser.tracked)
        .collect();
    write(&out.join("tracked.json"), json!({ "preferences": tracked }))
}
