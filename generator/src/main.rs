mod browser;
mod cpp;
mod firefox;
mod names;
mod net;
mod policies;
mod preferences;
mod preprocess;
mod spec;
mod tree;
mod vivaldi;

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
struct Args {
    /// JSON file with the source of each browser
    sources: PathBuf,
    /// Directory to write
    #[arg(default_value = "data")]
    out: PathBuf,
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
            Source::Firefox(directory) => {
                templates.insert(name, firefox::policies(directory)?);
            }
            _ => {}
        }
    }
    let newer = templates["firefox"].clone();
    for (name, spec) in templates.get_mut("firefox-esr").unwrap() {
        if let Some(newer) = newer.get(name) {
            firefox::describe(spec, newer);
        }
    }
    Ok(templates)
}

fn main() -> Result<()> {
    let args = Args::parse();
    let sources: BTreeMap<String, Source> =
        serde_json::from_str(&fs::read_to_string(&args.sources)?)?;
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
        fs::create_dir_all(args.out.join(directory))?;
    }
    for (vendor, policies) in &templates {
        println!("{vendor}: {} policies", policies.len());
        write(
            &args.out.join(format!("policies/{vendor}.json")),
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
        let content = json!({
            "policies": sources[name].templates(name),
            "preferences": browser.preferences,
            "localState": browser.local_state,
        });
        write(&args.out.join(format!("browsers/{name}.json")), content)?;
    }
    let tracked: BTreeSet<_> = browsers
        .values()
        .flat_map(|browser| &browser.tracked)
        .collect();
    write(
        &args.out.join("tracked.json"),
        json!({ "preferences": tracked }),
    )
}
