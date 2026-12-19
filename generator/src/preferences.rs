use std::collections::{BTreeMap, BTreeSet, HashSet};

use anyhow::Result;

use crate::cpp::{self, Source};
use crate::spec::Kind;
use crate::tree::Tree;

pub const ALLOWLIST: &str = "chrome/browser/extensions/api/settings_private/prefs_util.cc";
pub const BRAVE_ALLOWLIST: &str =
    "brave/browser/extensions/api/settings_private/brave_prefs_util.cc";
const TRACKED: &str = "chrome/browser/prefs/chrome_pref_service_factory.cc";

pub struct Preferences {
    pub settings: BTreeMap<String, Kind>,
    pub tracked: BTreeSet<String>,
}

fn kind(expression: &str) -> Option<Kind> {
    let (_, name) = expression.rsplit_once("PrefType::")?;
    Some(match name {
        "kBoolean" => Kind::Boolean,
        "kNumber" => Kind::Number,
        "kString" | "kUrl" => Kind::String,
        "kList" => Kind::List,
        "kDictionary" => Kind::Object,
        _ => return None,
    })
}

fn constants(
    tree: &Tree,
    sources: &[Source],
    disabled: &HashSet<String>,
) -> Result<BTreeMap<String, String>> {
    let mut strings: BTreeMap<_, _> = sources.iter().flat_map(Source::strings).collect();
    let mut seen = BTreeSet::new();
    let mut headers: BTreeSet<_> = sources.iter().flat_map(Source::includes).collect();
    while !headers.is_empty() {
        // Some headers only declare the names, and the file next to them defines them
        let paths: Vec<_> = headers
            .iter()
            .filter_map(|path| path.strip_suffix(".h"))
            .flat_map(|path| [format!("{path}.h"), format!("{path}.cc")])
            .flat_map(|path| [tree.shadow(&path), Some(path)])
            .flatten()
            .collect();
        seen.append(&mut headers);
        for (path, content) in tree.read(&paths)? {
            let source = Source::parse(&content, disabled);
            strings.extend(source.strings());
            // Others include the header that has the names
            if path.ends_with(".h") {
                headers.extend(
                    source
                        .includes()
                        .into_iter()
                        .filter(|path| path.contains("pref")),
                );
            }
        }
        headers.retain(|path| !seen.contains(path));
    }
    Ok(strings)
}

pub fn read(
    tree: &Tree,
    allowlists: &[&str],
    disabled: &HashSet<String>,
    computed: &BTreeMap<String, String>,
) -> Result<Preferences> {
    let paths: Vec<_> = allowlists
        .iter()
        .chain([&TRACKED])
        .map(|path| path.to_string())
        .collect();
    let files = tree.read(&paths)?;
    let sources: Vec<_> = paths
        .iter()
        .map(|path| Source::parse(&files[path], disabled))
        .collect();

    let strings = constants(tree, &sources, disabled)?;
    let (tracked, allowlists) = sources.split_last().unwrap();
    let tracked: Vec<_> = tracked
        .rows("kTrackedPrefs")
        .into_iter()
        .map(|mut row| row.swap_remove(1))
        .collect();
    let settings: Vec<_> = allowlists
        .iter()
        .flat_map(Source::entries)
        .filter_map(|(key, value)| Some((key, kind(&value)?)))
        .collect();

    let name = |key: &String| {
        computed
            .get(key)
            .cloned()
            .or_else(|| cpp::resolve(key, &strings))
            .unwrap_or_else(|| panic!("{key} couldn't be resolved"))
    };

    let mut settings: BTreeMap<_, _> = settings
        .iter()
        .map(|(key, kind)| (name(key), *kind))
        .collect();
    // The settings page computes these from others
    settings.retain(|name, _| !name.starts_with("generated."));

    let tracked = tracked.iter().map(name).collect();
    Ok(Preferences { settings, tracked })
}
