use std::collections::BTreeMap;

use serde_json::Value;

use crate::spec::Spec;

/// AllowedWithoutURLs = allowed_without_urls
fn words(name: &str) -> Vec<String> {
    let characters: Vec<_> = name.replace("URLs", "Urls").chars().collect();
    let mut words = vec![String::new()];
    for (index, character) in characters.iter().enumerate() {
        let after_lower = index > 0 && !characters[index - 1].is_uppercase();
        let before_lower = characters
            .get(index + 1)
            .is_some_and(|next| next.is_lowercase());
        let starts = character.is_uppercase() && (after_lower || before_lower);
        if starts || !character.is_alphanumeric() {
            words.push(String::new());
        }
        if character.is_alphanumeric() {
            words.last_mut().unwrap().extend(character.to_lowercase());
        }
    }
    words.retain(|word| !word.is_empty());
    words
}

const VERBS: [&str; 15] = [
    "allow",
    "allowed",
    "block",
    "blocked",
    "deny",
    "disable",
    "disabled",
    "disallow",
    "disallowed",
    "do",
    "enable",
    "enabled",
    "no",
    "not",
    "without",
];

fn shared(names: &[Vec<String>]) -> usize {
    let most = names
        .iter()
        .map(Vec::len)
        .min()
        .unwrap_or_default()
        .saturating_sub(1);
    let same = |index: &usize| {
        let word = &names[0][*index];
        !VERBS.contains(&word.as_str()) && names.iter().all(|name| name[*index] == *word)
    };
    (0..most).take_while(same).count()
}

fn plain(name: &str) -> String {
    match name {
        "enabled" | "enable" => "on".into(),
        "disabled" | "disable" => "off".into(),
        "allowed" => "allow".into(),
        "disallowed" | "disallow" => "block".into(),
        _ => name.replace("allowed-", "allow-"),
    }
}

/// Normalizes setting option names by stripping the setting prefix and removing
/// shared leading or trailing words across entries
pub fn clean<'a>(
    setting: &str,
    values: impl Iterator<Item = (&'a str, &'a Value)>,
) -> BTreeMap<String, i64> {
    let (mut names, numbers): (Vec<_>, Vec<_>) = values
        .filter_map(|(name, value)| {
            let name = name
                .strip_prefix(setting)
                .filter(|rest| !rest.is_empty())
                .unwrap_or(name);
            Some((words(name), value.as_i64()?))
        })
        .unzip();
    if names.len() > 1 {
        for _ in 0..2 {
            let count = shared(&names);
            for name in &mut names {
                name.drain(..count);
                name.reverse();
            }
        }
    }
    names
        .into_iter()
        .map(|name| plain(&name.join("-")))
        .zip(numbers)
        .collect()
}

pub fn correct(
    setting: &str,
    spec: &mut Spec,
    overrides: &BTreeMap<String, BTreeMap<String, i64>>,
) {
    for (name, number) in overrides.get(setting).into_iter().flatten() {
        if spec.values.is_empty() || spec.values.iter().any(|choice| choice.value == *number) {
            spec.names.retain(|_, other| other != number);
            spec.names.insert(name.clone(), *number);
        }
    }
    let coded = spec
        .values
        .iter()
        .filter(|choice| choice.value.is_i64())
        .count();
    assert!(coded == 0 || spec.names.len() == coded, "{setting}");
}
