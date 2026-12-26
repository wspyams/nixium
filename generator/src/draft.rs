use std::collections::{BTreeMap, BTreeSet};
use std::fmt::Write;
use std::fs;
use std::path::{Path, PathBuf};

use anyhow::{Result, ensure};
use regex::Regex;
use serde_json::{Value, json};

use crate::extensions::{self, Files, addon, newest, package, parse, unpack};
use crate::net;
use crate::script::{self, Candidate};

fn manifests(files: &Files) -> impl Iterator<Item = Value> {
    files
        .iter()
        .filter(|(path, _)| path.contains("manifest") && path.ends_with(".json"))
        .filter_map(|(_, text)| parse(text))
}

fn schema(files: &Files) -> Option<String> {
    let name = manifests(files)
        .find_map(|manifest| Some(manifest["storage"]["managed_schema"].as_str()?.to_owned()))?;
    let name = name.trim_start_matches(['.', '/']);
    files.keys().find(|path| path.ends_with(name)).cloned()
}

fn first(pattern: &str, texts: impl Iterator<Item = String>) -> Option<String> {
    let pattern = Regex::new(pattern).unwrap();
    texts
        .into_iter()
        .find_map(|text| Some(pattern.captures(&text)?[1].to_owned()))
}

struct Use {
    place: String,
    area: String,
    key: Option<String>,
}

fn uses(files: &Files, object: &str) -> Vec<Use> {
    let used = Regex::new(
        r#"storage\??\.(sync|local)\b(?:\??\.[gs]et\(\s*(?:\[?\s*["']([\w$-]+)["']|\{\s*["']?([\w$-]+)["']?\s*:))?"#,
    )
    .unwrap();
    let find = |near: bool| -> Vec<Use> {
        files
            .iter()
            .filter(|(path, text)| script::is_source(path) && (!near || text.contains(object)))
            .flat_map(|(path, text)| {
                used.captures_iter(text).map(move |found| Use {
                    place: format!(
                        "{path}:{}",
                        text[..found.get(0).unwrap().start()].lines().count()
                    ),
                    area: found[1].to_owned(),
                    key: found
                        .get(2)
                        .or(found.get(3))
                        .map(|key| key.as_str().to_owned()),
                })
            })
            .collect()
    };
    let object = find(true);
    if object.is_empty() {
        find(false)
    } else {
        object
    }
}

pub struct Draft {
    pub file: String,
    pub text: String,
    pub evidence: Vec<String>,
}

pub fn draft(source: &str) -> Result<Draft> {
    let github = r"^(?:https://github\.com/)?([\w-]+/[\w.-]+?)(?:\.git)?(?:[/#?].*)?$";
    let mut repository = first(github, [source.to_owned()].into_iter());
    let listing = match &repository {
        Some(_) => Value::Null,
        None => {
            let listing = addon(source, "")?;
            let pages = ["homepage", "support_url"].map(|page| {
                let url = listing[page]["url"].as_object();
                url.and_then(|url| url.values().next()?.as_str())
                    .filter(|url| url.starts_with("https://github.com/"))
                    .unwrap_or_default()
                    .to_owned()
            });
            repository = first(github, pages.into_iter());
            listing
        }
    };

    // The package is what runs, but the names in it are often not readable
    let read = |files: &Files| (script::candidate(files), schema(files));
    let mut files = match &listing["current_version"] {
        Value::Null => Files::new(),
        version => package(version)?,
    };
    let (mut defaults, mut managed) = read(&files);
    let mut tag = None;
    if defaults.is_none()
        && managed.is_none()
        && let Some(repository) = &repository
        && let Ok(newest) = newest(repository)
    {
        let archive = net::get(&format!(
            "https://codeload.github.com/{repository}/zip/refs/tags/{newest}"
        ))?;
        files = unpack(archive)?
            .into_iter()
            .filter_map(|(path, text)| Some((path.split_once('/')?.1.to_owned(), text)))
            .collect();
        (defaults, managed) = read(&files);
        tag = Some(newest);
    }

    let firefox = listing["guid"].as_str().map(str::to_owned).or_else(|| {
        manifests(&files).find_map(|manifest| {
            let id = ["browser_specific_settings", "applications"]
                .iter()
                .find_map(|key| manifest[key]["gecko"]["id"].as_str())?;
            Some(id.to_owned())
        })
    });
    let store = r"(?:chromewebstore\.google|chrome\.google)\.com/[\w/-]*\b([a-p]{32})\b";
    let chromium = first(
        store,
        files
            .iter()
            .filter(|(path, _)| path.ends_with(".md"))
            .map(|(_, text)| text.clone()),
    );
    ensure!(
        firefox.is_some() || chromium.is_some(),
        "{source} has no ID of an extension"
    );

    let language = listing["default_locale"].as_str().unwrap_or_default();
    let (name, file) = match (&repository, &listing["slug"]) {
        (_, Value::String(slug)) => (listing["name"][language].as_str().unwrap_or(slug), &**slug),
        (Some(repository), _) => {
            let (_, name) = repository.split_once('/').unwrap();
            (name, name)
        }
        _ => unreachable!(),
    };

    let mut text = String::from("{\n");
    let mut line = |key: &str, value: Value| {
        // A string of Nix, which would run what is in `${}`
        let value = value.to_string().replace("${", "\\${");
        writeln!(text, "  {key} = {value};").unwrap();
    };
    line("name", json!(name));
    for (engine, id) in [("chromium", &chromium), ("firefox", &firefox)] {
        if let Some(id) = id {
            line(&format!("ids.{engine}"), json!(id));
        }
    }
    if let (Some(tag), Some(repository)) = (&tag, &repository)
        && (managed.is_some() || defaults.is_some())
    {
        line("repository", json!(repository));
        let start = tag.find(|character: char| character.is_ascii_digit());
        line(
            "tag",
            json!(format!("{}{{version}}", &tag[..start.unwrap_or(0)])),
        );
    }
    let mut evidence = Vec::new();
    if let Some(schema) = &managed {
        line("schema", json!(schema));
        line("storage", json!("managed"));
        evidence.push(format!("schema in {schema}"));
    } else if let Some(Candidate { path, object }) = &defaults {
        line("defaults", json!(path));
        line("object", json!(object));
        let uses = uses(&files, object);
        let of = |area: &str| uses.iter().filter(|used| used.area == area).count();
        let area = match object.split('.').collect::<Vec<_>>()[..] {
            ["storage", area, _] => area,
            _ if of("sync") > of("local") => "sync",
            _ => "local",
        };
        line("storage", json!(area));

        let whole = Regex::new(r"(?i)settings|options|prefs|preferences|config").unwrap();
        let keys: BTreeSet<_> = uses
            .iter()
            .filter(|used| used.area == area)
            .filter_map(|used| used.key.as_ref())
            .filter(|key| whole.is_match(key))
            .collect();
        if let Some(key) = keys.first().filter(|_| keys.len() == 1)
            && !object.starts_with("storage.")
        {
            line("path", json!([key]));
        }
        evidence.push(format!("{object} in {path}"));
        evidence.extend(uses.iter().take(5).map(|used| {
            let key = used.key.as_deref().unwrap_or("?");
            format!("{} {} in {}", used.area, key, used.place)
        }));
    }
    text.push_str("}\n");
    Ok(Draft {
        file: file.to_lowercase(),
        text,
        evidence,
    })
}

pub fn write(source: &str) -> Result<PathBuf> {
    let draft = draft(source)?;
    let file = PathBuf::from(format!("{}.nix", draft.file));
    ensure!(!file.exists(), "{} is already there", file.display());
    fs::write(&file, draft.text)?;
    println!("{}: check every line of it", file.display());
    for line in draft.evidence {
        println!("  {line}");
    }
    Ok(file)
}

pub fn survey(sources: &[String], directory: &Path) -> Result<()> {
    fs::create_dir_all(directory)?;
    let mut report = BTreeMap::new();
    for source in sources {
        let mut entry = json!({});
        let result = draft(source).and_then(|draft| {
            entry["evidence"] = json!(draft.evidence);
            let file = directory.join(format!("{}.nix", draft.file));
            fs::write(&file, draft.text)?;
            extensions::generate(&file, true)
        });
        match result {
            Ok(Some(found)) => {
                entry["settings"] = json!(found.settings);
                entry["secrets"] = json!(found.secrets);
            }
            Ok(None) => entry["problem"] = json!("found no settings"),
            Err(error) => entry["problem"] = json!(error.to_string()),
        }
        report.insert(source, entry);
        fs::write(
            directory.join("report.json"),
            serde_json::to_string_pretty(&report)? + "\n",
        )?;
    }
    Ok(())
}
