use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};
use serde_json::Value;

/// The names of the types in `modules/common/settings.nix`
#[derive(Clone, Copy, Debug, Deserialize, PartialEq, Eq, Serialize)]
#[serde(rename_all = "lowercase")]
pub enum Kind {
    Any,
    Boolean,
    Integer,
    List,
    Number,
    Object,
    String,
    Strings,
}

#[derive(Clone, Debug, Serialize)]
pub struct Choice {
    pub value: Value,
    pub caption: String,
}

#[derive(Clone, Debug, Serialize)]
pub struct Spec {
    #[serde(rename = "type")]
    pub kind: Kind,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub caption: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub default: Option<Value>,
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub values: Vec<Choice>,
    #[serde(skip_serializing_if = "BTreeMap::is_empty")]
    pub names: BTreeMap<String, i64>,
    #[serde(skip_serializing_if = "BTreeMap::is_empty")]
    pub options: BTreeMap<String, Spec>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub items: Option<Box<Spec>>,
    /// The bit of a boolean in a number that has several
    #[serde(skip_serializing_if = "Option::is_none")]
    pub flag: Option<i64>,
    #[serde(skip_serializing_if = "std::ops::Not::not")]
    pub required: bool,
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub either: Vec<Spec>,
}

impl From<Kind> for Spec {
    fn from(kind: Kind) -> Self {
        Self {
            kind,
            caption: None,
            default: None,
            values: Vec::new(),
            names: BTreeMap::new(),
            options: BTreeMap::new(),
            items: None,
            flag: None,
            required: false,
            either: Vec::new(),
        }
    }
}

pub fn one_line(text: &str) -> String {
    text.split_whitespace().collect::<Vec<_>>().join(" ")
}
