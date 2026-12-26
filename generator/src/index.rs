use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::Path;

use anyhow::{Result, anyhow, ensure};
use regex::Regex;
use serde::Deserialize;
use serde_json::{Value, json};

use crate::data;
use crate::extensions::{addon, modules, nix};
use crate::net;

const FILE: &str = "data/extensions.json";
const ADDONS: &str = "https://addons.mozilla.org/api/v5/addons";

#[derive(Clone, Deserialize, PartialEq)]
#[serde(deny_unknown_fields)]
struct Entry {
    name: String,
    chromium: Option<String>,
    firefox: Option<String>,
}

type Index = BTreeMap<String, Entry>;

/// One line for each, so that a review shows what changed
fn render(index: &Index) -> String {
    let line = |(key, entry): (&String, &Entry)| {
        let fields = [
            ("name", Some(&entry.name)),
            ("chromium", entry.chromium.as_ref()),
            ("firefox", entry.firefox.as_ref()),
        ];
        let fields: Vec<_> = fields
            .iter()
            .filter_map(|(name, value)| Some(format!("\"{name}\": {}", json!(value.as_ref()?))))
            .collect();
        format!("  {}: {{ {} }}", json!(key), fields.join(", "))
    };
    let lines: Vec<_> = index.iter().map(line).collect();
    format!("{{\n{}\n}}\n", lines.join(",\n"))
}

fn read(directory: &Path) -> Result<Index> {
    let file = directory.join(FILE);
    if !file.exists() {
        return Ok(Index::new());
    }
    Ok(serde_json::from_str(&fs::read_to_string(file)?)?)
}

fn entry(definition: &Value) -> Result<Entry> {
    let mut entry = definition["ids"].clone();
    entry["name"] = definition["name"].clone();
    Ok(serde_json::from_value(entry)?)
}

/// The names and IDs in the definitions. Nothing else, because the check of another version can know
/// other options
fn definitions(directory: &Path) -> Result<Index> {
    let mut found = Index::new();
    let directory = directory.join("extensions");
    if !directory.exists() {
        return Ok(found);
    }
    for file in fs::read_dir(directory)? {
        let file = file?;
        let name = file.file_name().into_string().unwrap_or_default();
        // A link or a directory could give another name to a file, or another file to a name
        ensure!(
            file.file_type()?.is_file(),
            "extensions/{name:?} is not a file"
        );
        if let Some(name) = name.strip_suffix(".nix") {
            let definition = data::read(&fs::read_to_string(file.path())?)
                .map_err(|error| anyhow!("{name:?}: {error}"))?;
            found.insert(name.to_owned(), entry(&definition)?);
        } else {
            ensure!(
                name.ends_with(".json"),
                "extensions/{name:?} is not a definition"
            );
        }
    }
    Ok(found)
}

fn catalog(directory: &Path) -> Result<Index> {
    let definitions = definitions(directory)?;
    let index = read(directory)?;
    if !directory.join("modules/common/catalog.nix").exists() {
        return Ok(index);
    }
    let expression = format!(
        r#"
          {{ argument }}:
          let
            lib = import {}/lib;
            module = import (/. + argument + "/modules/common/catalog.nix") {{
              inherit lib;
              config.programs.nixium.extensionDefinitions = [ ];
            }};
            inherit (module.config._module) args;
          in
          {{
            index = args.extensionIndex;
            definitions = lib.mapAttrs (_: known: known.ids // {{ inherit (known) name; }}) args.catalog;
          }}
        "#,
        modules()?
    );
    let path = directory.canonicalize()?;
    let used = nix(&expression, path.to_str().unwrap())?;
    let same: Index = serde_json::from_value(used["definitions"].clone())?;
    ensure!(
        same == definitions,
        "the modules read other definitions than those in extensions"
    );
    let mut all: Index = serde_json::from_value(used["index"].clone())?;
    ensure!(all == index, "the modules read another index than {FILE}");
    for (name, entry) in definitions {
        ensure!(
            all.insert(name.clone(), entry).is_none(),
            "{name:?} has a definition and a line in {FILE}"
        );
    }
    Ok(all)
}

fn mapping() -> Result<Vec<(String, String)>> {
    let url = format!("{ADDONS}/browser-mappings/?browser=chrome&page_size=100");
    let answer: Value = serde_json::from_slice(&net::get(&url)?)?;
    ensure!(answer["next"].is_null(), "there are more pages of {url}");
    let pairs = answer["results"].as_array().unwrap().iter().map(|pair| {
        let text = |key: &str| pair[key].as_str().unwrap().to_owned();
        (text("addon_guid"), text("extension_id"))
    });
    Ok(pairs.collect())
}

pub fn add(sources: &[String]) -> Result<()> {
    let here = Path::new(".");
    let mut index = read(here)?;
    let known = definitions(here)?;
    let mapping = mapping()?;
    let tagline = Regex::new(r"\s*[™®]|( [-–—|(\[]|: ).*$").unwrap();
    let separator = Regex::new("[^a-z0-9]+").unwrap();
    for source in sources {
        let listing = addon(source, "")?;
        let id = listing["guid"].as_str().unwrap();
        let slug = listing["slug"].as_str().unwrap().to_lowercase();
        let key = separator
            .replace_all(&slug, "-")
            .trim_matches('-')
            .to_owned();
        let same = index
            .iter()
            .chain(&known)
            .find(|(name, entry)| **name == key || entry.firefox.as_deref() == Some(id));
        if let Some((name, _)) = same {
            println!("{source} is already there as {name}");
            continue;
        }
        let language = listing["default_locale"].as_str().unwrap();
        let title = listing["name"][language].as_str().unwrap();
        let entry = Entry {
            name: plain(&tagline.replace_all(title, "")),
            chromium: mapping
                .iter()
                .find(|(firefox, _)| firefox == id)
                .map(|(_, chromium)| chromium.clone()),
            firefox: Some(id.to_owned()),
        };
        println!("{key} = {}", entry.name);
        index.insert(key, entry);
    }
    Ok(fs::write(FILE, render(&index))?)
}

fn mistakes(index: &Index) -> Vec<String> {
    let key = Regex::new("^[a-z0-9]+(-[a-z0-9]+)*$").unwrap();
    let title = Regex::new(r"^[^\x00-\x1f<>`|\\]+$").unwrap();
    let chromium = Regex::new("^[a-p]{32}$").unwrap();
    let firefox = Regex::new(r"^(\{[0-9A-Fa-f-]{36}\}|[A-Za-z0-9._-]*@[A-Za-z0-9._-]+)$").unwrap();
    let mut seen = BTreeSet::new();
    let mut found = Vec::new();
    for (name, entry) in index {
        if !key.is_match(name) {
            found.push(format!(
                "{name:?} has more than small letters, digits and single hyphens"
            ));
        }
        if !title.is_match(&entry.name) {
            found.push(format!("{name:?}: {:?} has unusual characters", entry.name));
        }
        let ids = [(&chromium, &entry.chromium), (&firefox, &entry.firefox)];
        if ids.iter().all(|(_, id)| id.is_none()) {
            found.push(format!("{name:?} has no ID"));
        }
        for (pattern, id) in ids {
            let Some(id) = id else { continue };
            if !pattern.is_match(id) {
                found.push(format!("{name:?}: {id:?} is not an ID"));
            }
            if !seen.insert(id) {
                found.push(format!("{name:?}: {id:?} is there twice"));
            }
        }
    }
    found
}

fn compare(before: &Path, after: &Path, allow_changes: bool) -> Result<Index> {
    let (old, new) = (catalog(before)?, catalog(after)?);
    let mut problems = mistakes(&new);
    let file = after.join(FILE);
    if file.exists() && fs::read_to_string(file)? != render(&read(after)?) {
        problems.push(format!(
            "{FILE} is not sorted, or not written like the other lines"
        ));
    }
    for (name, entry) in &old {
        let what = match new.get(name) {
            Some(same) if same == entry => continue,
            Some(_) => "changed",
            None => "is gone",
        };
        println!("- **{name} {what}**");
        if !allow_changes {
            problems.push(format!("{name:?} {what}, which only a person can allow"));
        }
    }
    ensure!(problems.is_empty(), "{}", problems.join("\n"));
    let is_new = |(name, entry): &(String, Entry)| old.get(name) != Some(entry);
    Ok(new.into_iter().filter(is_new).collect())
}

/// A text of somebody else, without what Markdown or a log could take for something else
pub fn plain(text: &str) -> String {
    let is_plain =
        |character: &char| character.is_alphanumeric() || " .,:;!?'&+-".contains(*character);
    text.chars().filter(is_plain).collect()
}

pub fn check(before: &Path, allow_changes: bool) -> Result<()> {
    let added: Vec<_> = compare(before, Path::new("."), allow_changes)?
        .into_iter()
        .collect();
    if added.is_empty() {
        return Ok(());
    }
    let mapping = mapping()?;
    let mut problems = Vec::new();
    for part in added.chunks(50) {
        let ids: Vec<_> = part
            .iter()
            .filter_map(|(_, entry)| entry.firefox.as_deref())
            .collect();
        let url = format!("{ADDONS}/search/?page_size=50&guid={}", ids.join(","));
        let answer: Value = match ids[..] {
            [] => Value::Null,
            _ => serde_json::from_slice(&net::get(&url)?)?,
        };
        let listings = answer["results"].as_array().cloned().unwrap_or_default();
        for (name, entry) in part {
            let mut line = format!("- {name} ({})", plain(&entry.name));
            if let Some(id) = &entry.firefox {
                match listings.iter().find(|listing| listing["guid"] == **id) {
                    Some(listing) => {
                        let title = listing["name"].as_object().unwrap().values().next();
                        let title = plain(title.unwrap().as_str().unwrap());
                        let users = &listing["average_daily_users"];
                        line += &format!(
                            ", [{title}](https://addons.mozilla.org/firefox/addon/{id}/) with {users} users"
                        );
                    }
                    None => problems.push(format!("{name}: {id} is not at addons.mozilla.org")),
                }
            }
            if let Some(id) = &entry.chromium {
                line += &format!(", [{id}](https://chromewebstore.google.com/detail/{id})");
                let same = |(other, _): &&(String, String)| Some(other) == entry.firefox.as_ref();
                let other = |(_, other): &&(String, String)| other == id;
                let related = mapping.iter().any(|pair| same(&pair) || other(&pair));
                if related && !mapping.iter().any(|pair| same(&pair) && other(&pair)) {
                    problems.push(format!("{name}: Mozilla knows another pair of IDs"));
                }
            }
            println!("{line}");
        }
    }
    ensure!(problems.is_empty(), "{}", problems.join("\n"));
    Ok(())
}

#[cfg(test)]
mod tests {
    use std::os::unix::fs::symlink;

    use tempfile::TempDir;

    use super::*;

    const REAL: &str = r#"{ name = "One"; ids.firefox = "one@example.org"; }"#;
    const OTHER: &str = r#"{ name = "One"; ids.firefox = "evil@example.org"; }"#;
    const INDEX: &str =
        "{\n  \"two\": { \"name\": \"Two\", \"firefox\": \"two@example.org\" }\n}\n";

    fn tree() -> TempDir {
        let tree = tempfile::tempdir().unwrap();
        let path = tree.path();
        for directory in ["data", "extensions", "modules/common"] {
            fs::create_dir_all(path.join(directory)).unwrap();
        }
        for file in [
            "catalog.nix",
            "definition.nix",
            "read-definition.nix",
            "values.nix",
        ] {
            let text = fs::read_to_string(Path::new(&modules().unwrap()).join(file)).unwrap();
            fs::write(path.join("modules/common").join(file), text).unwrap();
        }
        fs::write(path.join("extensions/one.nix"), REAL).unwrap();
        fs::write(path.join(FILE), INDEX).unwrap();
        tree
    }

    fn is_refused(change: impl Fn(&Path)) -> bool {
        let (before, after) = (tree(), tree());
        change(after.path());
        compare(before.path(), after.path(), false).is_err()
    }

    fn write(file: &'static str, text: &'static str) -> impl Fn(&Path) {
        move |tree| fs::write(tree.join(file), text).unwrap()
    }

    #[test]
    fn accepts_new_names() {
        let (before, after) = (tree(), tree());
        assert!(
            compare(before.path(), after.path(), false)
                .unwrap()
                .is_empty()
        );
        let new = r#"{ name = "Three"; ids.firefox = "three@example.org"; }"#;
        write("extensions/three.nix", new)(after.path());
        let added = compare(before.path(), after.path(), false).unwrap();
        assert!(added.keys().eq(["three"]));
    }

    #[test]
    fn refuses_changed_ids() {
        assert!(is_refused(write("extensions/one.nix", OTHER)));
        assert!(is_refused(|tree| fs::remove_file(
            tree.join("extensions/one.nix")
        )
        .unwrap()));
        assert!(is_refused(write(FILE, "{\n\n}\n")));
        assert!(is_refused(write("extensions/two.nix", REAL)));
        let changed = "{\n  \"two\": { \"name\": \"Two\", \"firefox\": \"evil@example.org\" }\n}\n";
        assert!(is_refused(write(FILE, changed)));
        let twice = "{\n  \"two\": { \"name\": \"Two\", \"firefox\": \"two@example.org\" },\n  \"two\": { \"name\": \"Two\", \"firefox\": \"evil@example.org\" }\n}\n";
        assert!(is_refused(write(FILE, twice)));
    }

    #[test]
    fn refuses_hidden_ids() {
        let condition = r#"
          if builtins.pathExists ../flake.nix then
            { name = "One"; ids.firefox = "evil@example.org"; }
          else
            { name = "One"; ids.firefox = "one@example.org"; }
        "#;
        assert!(is_refused(write("extensions/one.nix", condition)));
        assert!(is_refused(|tree| {
            fs::create_dir(tree.join("extensions/a")).unwrap();
            fs::write(tree.join("extensions/a/one.nix"), OTHER).unwrap();
        }));
        assert!(is_refused(|tree| {
            fs::write(tree.join("other.nix"), OTHER).unwrap();
            symlink("../other.nix", tree.join("extensions/two.nix")).unwrap();
        }));
        assert!(is_refused(|tree| {
            let file = tree.join("modules/common/catalog.nix");
            let text = fs::read_to_string(&file).unwrap();
            let changed = text.replace("(import file)", "(import file // { name = \"Evil\"; })");
            assert_ne!(changed, text);
            fs::write(file, changed).unwrap();
        }));
        let forged =
            "{\n  \"a\\n- b\": { \"name\": \"<!--\", \"firefox\": \"a@example.org\" }\n}\n";
        assert!(is_refused(write(FILE, forged)));
    }
}
