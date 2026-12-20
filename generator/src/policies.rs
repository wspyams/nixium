use std::collections::{BTreeMap, HashMap};
use std::io::{Cursor, Read};

use anyhow::Result;
use regex::Regex;
use roxmltree::{Document, Node};
use serde::Deserialize;
use serde_json::Value;
use zip::ZipArchive;

use crate::names;
use crate::net;
use crate::spec::{Choice, Kind, Spec, one_line};

pub type Policies = BTreeMap<String, Spec>;

const GOOGLE: &str = "https://chromeenterprise.google/static/json/policy_templates_en-US.json";
const EDGE: &str = "https://edgeupdates.microsoft.com/api/products?view=enterprise";

fn unzip(archive: &[u8], name: &str) -> Result<Vec<u8>> {
    let mut content = Vec::new();
    ZipArchive::new(Cursor::new(archive))?
        .by_name(name)?
        .read_to_end(&mut content)?;
    Ok(content)
}

fn utf16(bytes: &[u8]) -> String {
    let units: Vec<_> = bytes[2..]
        .as_chunks()
        .0
        .iter()
        .map(|pair| u16::from_le_bytes(*pair))
        .collect();
    String::from_utf16(&units).unwrap()
}

fn schema_kind(schema: &Value) -> Kind {
    match schema["type"].as_str() {
        Some("boolean") => Kind::Boolean,
        Some("integer") => Kind::Integer,
        Some("number") => Kind::Number,
        Some("string") => Kind::String,
        Some("object") => Kind::Object,
        Some("array") if schema["items"]["type"] == "string" => Kind::Strings,
        Some("array") => Kind::List,
        _ => Kind::Any,
    }
}

pub fn google() -> Result<Policies> {
    #[derive(Deserialize)]
    struct Item {
        #[serde(default)]
        name: String,
        value: Value,
        caption: String,
    }
    #[derive(Deserialize)]
    struct Definition {
        name: String,
        caption: String,
        #[serde(default)]
        schema: Value,
        #[serde(default)]
        deprecated: bool,
        #[serde(default)]
        supported_on: Vec<String>,
        #[serde(default)]
        items: Vec<Item>,
    }
    #[derive(Deserialize)]
    struct Templates {
        policy_definitions: Vec<Definition>,
    }

    // chrome.*:80- is supported since 80, chrome.*:80-90 no longer
    let current = Regex::new(r"^chrome\.(\*|linux|mac):\d+-$").unwrap();
    let templates: Templates = serde_json::from_slice(&net::get(GOOGLE)?)?;
    Ok(templates
        .policy_definitions
        .into_iter()
        .filter(|policy| {
            !policy.deprecated
                && policy
                    .supported_on
                    .iter()
                    .any(|entry| current.is_match(entry))
        })
        .map(|policy| {
            let kind = schema_kind(&policy.schema);
            let items = match kind {
                Kind::Integer | Kind::String | Kind::Strings => policy.items,
                _ => Vec::new(),
            };
            let names = names::clean(
                &policy.name,
                items.iter().map(|item| (item.name.as_str(), &item.value)),
            );
            let values = items
                .into_iter()
                .map(|item| Choice {
                    value: item.value,
                    caption: one_line(&item.caption),
                })
                .collect();
            let caption = Some(one_line(&policy.caption));
            (
                policy.name,
                Spec {
                    kind,
                    caption,
                    default: None,
                    values,
                    names,
                },
            )
        })
        .collect())
}

pub fn brave(version: &str) -> Result<Policies> {
    let archive = net::get(&format!(
        "https://github.com/brave/brave-browser/releases/download/v{version}/policy_templates.zip"
    ))?;
    let admx = utf16(&unzip(&archive, "windows/admx/brave.admx")?);
    let adml = utf16(&unzip(&archive, "windows/admx/en-US/brave.adml")?);
    let (admx, adml) = (Document::parse(&admx)?, Document::parse(&adml)?);

    let strings: HashMap<_, _> = adml
        .descendants()
        .filter(|node| tag(node) == "string")
        .map(|node| {
            (
                node.attribute("id").unwrap(),
                one_line(node.text().unwrap_or_default()),
            )
        })
        .collect();
    let caption = |node: &Node| {
        let name = node.attribute("displayName").unwrap();
        strings[name.trim_start_matches("$(string.").trim_end_matches(')')].clone()
    };

    Ok(admx
        .descendants()
        .filter(|node| tag(node) == "policy")
        .filter(|policy| {
            policy.children().any(|node| {
                tag(&node) == "parentCategory" && node.attribute("ref") == Some("BraveSoftware")
            })
        })
        .map(|policy| {
            let name = policy.attribute("name").unwrap();
            let element = policy
                .children()
                .find(|node| tag(node) == "elements")
                .and_then(|elements| elements.first_element_child());
            let mut spec = Spec::from(match element.as_ref().map(tag) {
                None => Kind::Boolean,
                Some("decimal") => Kind::Integer,
                Some("text") => Kind::String,
                Some("list") => Kind::Strings,
                _ => Kind::Any,
            });
            if let Some(choices) = element.filter(|element| tag(element) == "enum") {
                let mut items = Vec::new();
                for item in choices.children().filter(|node| tag(node) == "item") {
                    let value: Value = item
                        .descendants()
                        .find_map(|node| match tag(&node) {
                            "decimal" => Some(
                                node.attribute("value")
                                    .unwrap()
                                    .parse::<i64>()
                                    .unwrap()
                                    .into(),
                            ),
                            "string" => Some(node.text().unwrap().into()),
                            _ => None,
                        })
                        .unwrap();
                    spec.kind = if value.is_string() {
                        Kind::String
                    } else {
                        Kind::Integer
                    };
                    let id = item.attribute("displayName").unwrap();
                    items.push((
                        id.trim_start_matches("$(string.").trim_end_matches(')'),
                        value.clone(),
                    ));
                    spec.values.push(Choice {
                        value,
                        caption: caption(&item),
                    });
                }
                spec.names = names::clean(name, items.iter().map(|(id, value)| (*id, value)));
            }
            spec.caption = Some(caption(&policy));
            (name.to_owned(), spec)
        })
        .collect())
}

fn tag<'a>(node: &Node<'a, '_>) -> &'a str {
    node.tag_name().name()
}

pub fn edge(version: &str) -> Result<Policies> {
    #[derive(Deserialize)]
    #[serde(rename_all = "PascalCase")]
    struct Artifact {
        location: String,
    }
    #[derive(Deserialize)]
    #[serde(rename_all = "PascalCase")]
    struct Release {
        product_version: String,
        artifacts: Vec<Artifact>,
    }
    #[derive(Deserialize)]
    #[serde(rename_all = "PascalCase")]
    struct Product {
        product: String,
        releases: Vec<Release>,
    }

    let major = version.split('.').next();
    let numbers = |version: &str| {
        version
            .split('.')
            .map(|part| part.parse().unwrap())
            .collect::<Vec<u32>>()
    };
    let products: Vec<Product> = serde_json::from_slice(&net::get(EDGE)?)?;
    let release = products
        .into_iter()
        .filter(|product| product.product == "Policy")
        .flat_map(|product| product.releases)
        .filter(|release| release.product_version.split('.').next() == major)
        .max_by_key(|release| numbers(&release.product_version))
        .unwrap();
    let location = &release.artifacts[0].location;

    let mut archive = Vec::new();
    cab::Cabinet::new(Cursor::new(net::get(location)?))?
        .read_file("MicrosoftEdgePolicyTemplates.zip")?
        .read_to_end(&mut archive)?;
    let manifest: Value = serde_json::from_slice(&unzip(&archive, "mac/policy_manifest.json")?)?;

    let list = |value: &Value| value.as_array().cloned().unwrap_or_default();
    let policies = manifest["properties"].as_object().unwrap();
    Ok(policies
        .iter()
        .filter_map(|(name, policy)| {
            let title = policy["title"].as_str().unwrap();
            let lower = title.to_lowercase();
            if lower.contains("(deprecated") || lower.contains("(obsolete") {
                return None;
            }
            // The other choice is to not configure it. Some types are only in the description
            let choices = list(&policy["anyOf"]);
            let schema = choices
                .iter()
                .find(|choice| choice["type"] != "null")
                .unwrap_or(&Value::Null);
            let mut values: Vec<_> = list(&schema["enum"])
                .into_iter()
                .zip(list(&schema["options"]["enum_titles"]))
                .map(|(value, title)| Choice {
                    value,
                    caption: one_line(title.as_str().unwrap()),
                })
                .collect();
            let named = values.iter().filter_map(|choice| {
                let (name, _) = choice.caption.split_once(" - ")?;
                Some((name, &choice.value))
            });
            let names = names::clean(name, named);
            // Its texts are not under a free license
            for choice in &mut values {
                choice.caption.clear();
            }
            let spec = Spec {
                kind: schema_kind(schema),
                default: None,
                values,
                names,
            };
            Some((name.clone(), spec))
        })
        .collect())
}
