use std::cell::RefCell;
use std::collections::{BTreeMap, HashMap};
use std::path::{Component, Path, PathBuf};
use std::rc::Rc;

use anyhow::Result;
use rayon::prelude::*;
use regex::Regex;
use serde_json::{Value, json};
use tree_sitter::{Node, Parser, Tree};

use crate::names;
use crate::spec::{Choice, Kind, Spec};

fn children<'a>(node: Node<'a>) -> Vec<Node<'a>> {
    node.named_children(&mut node.walk())
        .filter(|child| child.kind() != "comment")
        .collect()
}

fn find<'a, T>(node: Node<'a>, pick: &impl Fn(Node<'a>) -> Option<T>) -> Option<T> {
    // Minified scripts can be nested too deep for a function that calls itself
    let mut waiting = vec![node];
    while let Some(node) = waiting.pop() {
        if let Some(found) = pick(node) {
            return Some(found);
        }
        waiting.extend(children(node).into_iter().rev());
    }
    None
}

fn visit<'a>(node: Node<'a>, pick: &mut impl FnMut(Node<'a>)) {
    let mut waiting = vec![node];
    while let Some(node) = waiting.pop() {
        pick(node);
        waiting.extend(children(node).into_iter().rev());
    }
}

fn unescape(text: &str) -> String {
    let mut characters = text.chars().peekable();
    let mut result = String::new();
    while let Some(character) = characters.next() {
        if character != '\\' {
            result.push(character);
            continue;
        }
        let length = match characters.next() {
            Some('n') => {
                result.push('\n');
                continue;
            }
            Some('t') => {
                result.push('\t');
                continue;
            }
            Some('\n') => continue,
            Some('x') => 2,
            Some('u') => 4,
            other => {
                result.extend(other);
                continue;
            }
        };
        let digits: String = characters.by_ref().take(length).collect();
        result.extend(
            u32::from_str_radix(&digits, 16)
                .ok()
                .and_then(char::from_u32),
        );
    }
    result
}

fn literal(value: Value) -> Spec {
    let kind = match &value {
        Value::Bool(_) => Kind::Boolean,
        Value::Number(_) => Kind::Number,
        Value::String(_) => Kind::String,
        Value::Array(items) if !items.is_empty() && items.iter().all(Value::is_string) => {
            Kind::Strings
        }
        Value::Array(_) => Kind::List,
        Value::Object(_) => Kind::Object,
        Value::Null => Kind::Any,
    };
    Spec {
        default: Some(value),
        ..Spec::from(kind)
    }
}

fn known(spec: &Spec) -> Option<Value> {
    if spec.options.is_empty() {
        return spec.default.clone();
    }
    spec.options
        .iter()
        .map(|(name, spec)| Some((name.clone(), known(spec)?)))
        .collect()
}

struct Script {
    path: PathBuf,
    text: String,
    tree: Tree,
}

pub struct Scripts<'a> {
    fetch: &'a dyn Fn(&str) -> Result<Option<String>>,
    pub thorough: bool,
    read: RefCell<HashMap<PathBuf, Option<Rc<Script>>>>,
    /// The names that are being followed, which can lead back to themselves
    followed: RefCell<Vec<(PathBuf, String)>>,
}

impl Script {
    fn parse(path: &str, text: String) -> Self {
        let mut parser = Parser::new();
        parser
            .set_language(&tree_sitter_typescript::LANGUAGE_TYPESCRIPT.into())
            .unwrap();
        let tree = parser.parse(&text, None).unwrap();
        let path = path.into();
        Self { path, text, tree }
    }

    fn text(&self, node: Node) -> &str {
        &self.text[node.byte_range()]
    }

    fn string(&self, node: Node) -> Option<String> {
        let plain = children(node)
            .iter()
            .all(|child| child.kind() != "template_substitution");
        (matches!(node.kind(), "string" | "template_string") && plain).then(|| {
            let text = self.text(node);
            unescape(&text[1..text.len() - 1])
        })
    }

    fn requested<'a, 'b>(&'a self, node: Node<'b>) -> Option<(&'a str, Node<'b>)> {
        if node.kind() != "call_expression" {
            return None;
        }
        let name = self.text(node.child_by_field_name("function")?);
        let start = name.find("storage.").filter(|_| name.ends_with(".get"))?;
        let object = *children(node.child_by_field_name("arguments")?).first()?;
        (object.kind() == "object").then_some((&name[start..], object))
    }

    fn declared(&self, name: &str) -> Option<Node<'_>> {
        if name.starts_with("storage.") {
            let mut found = Vec::new();
            visit(self.tree.root_node(), &mut |node| {
                found.extend(self.requested(node).filter(|(other, _)| *other == name));
            });
            return found
                .into_iter()
                .map(|(_, object)| object)
                .max_by_key(|object| object.named_child_count());
        }
        find(self.tree.root_node(), &|node| {
            let (left, right) = match node.kind() {
                "variable_declarator" | "public_field_definition" => ("name", "value"),
                "assignment_expression" => ("left", "right"),
                "required_parameter" => ("pattern", "value"),
                "pair" => ("key", "value"),
                "function_declaration" => {
                    let same = self.text(node.child_by_field_name("name")?) == name;
                    return same.then(|| self.returned(node)).flatten();
                }
                "export_statement" if name == "default" => {
                    return node.child_by_field_name("value");
                }
                "interface_declaration" | "enum_declaration" | "type_alias_declaration" => {
                    let same = self.text(node.child_by_field_name("name")?) == name;
                    return same.then_some(node);
                }
                _ => return None,
            };
            let left = node.child_by_field_name(left)?;
            (self.text(left) == name)
                .then(|| node.child_by_field_name(right))
                .flatten()
        })
    }

    fn returned<'a>(&self, function: Node<'a>) -> Option<Node<'a>> {
        let mut last = None;
        visit(function.child_by_field_name("body")?, &mut |node| {
            if node.kind() == "return_statement" {
                last = children(node).first().copied().or(last);
            }
        });
        last
    }

    fn defaults(&self, node: Node) -> Option<(&str, usize)> {
        let (name, value) = match self.requested(node) {
            Some(requested) => requested,
            None => {
                let (name, value) = match node.kind() {
                    "variable_declarator" | "public_field_definition" => ("name", "value"),
                    "assignment_expression" => ("left", "right"),
                    "pair" => ("key", "value"),
                    _ => return None,
                };
                let value = find(node.child_by_field_name(value)?, &|part| {
                    (part.kind() == "object").then_some(part)
                })?;
                (self.text(node.child_by_field_name(name)?), value)
            }
        };
        let plain = [
            "true",
            "false",
            "string",
            "number",
            "array",
            "unary_expression",
        ];
        let count = children(value)
            .iter()
            .filter_map(|pair| pair.child_by_field_name("value"))
            .filter(|value| plain.contains(&value.kind()))
            .count();
        (count > 1).then_some((name, count))
    }

    fn imported(&self, name: &str) -> Option<(PathBuf, String)> {
        find(self.tree.root_node(), &|node| {
            if node.kind() != "import_statement" {
                return None;
            }
            let theirs = find(node, &|part| match part.kind() {
                "import_specifier" => {
                    let theirs = part.child_by_field_name("name")?;
                    let ours = part.child_by_field_name("alias").unwrap_or(theirs);
                    (self.text(ours) == name).then(|| self.text(theirs).to_owned())
                }
                "import_clause" => {
                    let first = children(part)[0];
                    (first.kind() == "identifier" && self.text(first) == name)
                        .then(|| "default".to_owned())
                }
                _ => None,
            })?;
            Some((self.source(node)?, theirs))
        })
    }

    fn exported(&self) -> Vec<PathBuf> {
        children(self.tree.root_node())
            .into_iter()
            .filter(|node| node.kind() == "export_statement" && children(*node).len() == 1)
            .filter_map(|node| self.source(node))
            .collect()
    }

    fn source(&self, node: Node) -> Option<PathBuf> {
        let source = self.string(node.child_by_field_name("source")?)?;
        let (mut path, source) = match source.strip_prefix("@/") {
            Some(source) => (PathBuf::from("src"), source),
            None if source.starts_with('.') => (self.path.parent()?.to_owned(), &*source),
            None => return None,
        };
        for part in Path::new(source).components() {
            match part {
                Component::ParentDir => drop(path.pop()),
                Component::Normal(part) => path.push(part),
                _ => {}
            }
        }
        Some(path)
    }
}

impl<'a> Scripts<'a> {
    pub fn new(fetch: &'a dyn Fn(&str) -> Result<Option<String>>) -> Self {
        Self {
            fetch,
            thorough: false,
            read: RefCell::default(),
            followed: RefCell::default(),
        }
    }

    fn open(&self, path: &Path) -> Option<Rc<Script>> {
        if let Some(script) = self.read.borrow().get(path) {
            return script.clone();
        }
        let name = path.to_str()?;
        let candidates = [
            name.to_owned(),
            format!("{name}.ts"),
            format!("{name}.js"),
            format!("{name}.d.ts"),
            format!("{name}/index.ts"),
            name.replace(".js", ".ts"),
        ];
        let script = candidates
            .iter()
            .filter(|name| name.ends_with("ts") || name.ends_with("js"))
            .find_map(|name| Some((name, (self.fetch)(name).unwrap()?)))
            .map(|(name, text)| Rc::new(Script::parse(name, text)));
        self.read
            .borrow_mut()
            .insert(path.to_owned(), script.clone());
        script
    }

    fn follow<T>(
        &self,
        script: &Script,
        name: &str,
        then: &dyn Fn(&Script, Node) -> Option<T>,
    ) -> Option<T> {
        if let Some(node) = script.declared(name) {
            let place = (script.path.clone(), name.to_owned());
            if self.followed.borrow().contains(&place) {
                return None;
            }
            self.followed.borrow_mut().push(place);
            let found = then(script, node);
            self.followed.borrow_mut().pop();
            return found;
        }
        if let Some((path, name)) = script.imported(name) {
            return self.follow(&*self.open(&path)?, &name, then);
        }
        script
            .exported()
            .iter()
            .find_map(|path| self.follow(&*self.open(path)?, name, then))
    }

    fn key(&self, script: &Script, node: Node) -> Option<String> {
        match node.kind() {
            "string" => script.string(node),
            "computed_property_name" => match known(&self.spec(script, children(node)[0])?)? {
                Value::String(name) => Some(name),
                _ => None,
            },
            _ => Some(script.text(node).to_owned()),
        }
    }

    fn object(&self, script: &Script, node: Node) -> Spec {
        let mut options = BTreeMap::new();
        for part in children(node) {
            match part.kind() {
                "pair" => {
                    let key = part.child_by_field_name("key").unwrap();
                    let Some(name) = self.key(script, key) else {
                        continue;
                    };
                    let value = part.child_by_field_name("value").unwrap();
                    options.insert(name, self.spec(script, value).unwrap_or(Kind::Any.into()));
                }
                "shorthand_property_identifier" => {
                    let spec = self.spec(script, part).unwrap_or(Kind::Any.into());
                    options.insert(script.text(part).to_owned(), spec);
                }
                "spread_element" => {
                    if let Some(spec) = self.spec(script, children(part)[0]) {
                        options.extend(spec.options);
                    }
                }
                _ => {}
            }
        }
        if options.is_empty() {
            return literal(json!({}));
        }
        Spec {
            options,
            ..Spec::from(Kind::Object)
        }
    }

    fn spec(&self, script: &Script, node: Node) -> Option<Spec> {
        match node.kind() {
            "true" => Some(literal(json!(true))),
            "false" => Some(literal(json!(false))),
            "null" => Some(literal(Value::Null)),
            "string" | "template_string" => Some(literal(script.string(node)?.into())),
            "number" => {
                let text = script.text(node).replace('_', "");
                Some(literal(serde_json::from_str(&text).ok()?))
            }
            "unary_expression" => {
                let argument = self.spec(script, node.child_by_field_name("argument")?)?;
                match script.text(node.child_by_field_name("operator")?) {
                    // `!0` in minified scripts
                    "!" => match argument.default {
                        Some(Value::Bool(value)) => Some(literal(json!(!value))),
                        Some(Value::Number(number)) => {
                            Some(literal(json!(number.as_f64() == Some(0.0))))
                        }
                        _ => Some(Kind::Boolean.into()),
                    },
                    "-" => Some(literal(
                        serde_json::from_str(&format!("-{}", known(&argument)?)).ok()?,
                    )),
                    _ => None,
                }
            }
            "binary_expression" => {
                let part = |name| known(&self.spec(script, node.child_by_field_name(name)?)?);
                match (
                    part("left")?,
                    script.text(node.child_by_field_name("operator")?),
                ) {
                    (Value::String(left), "+") => {
                        Some(literal((left + part("right")?.as_str()?).into()))
                    }
                    (Value::Number(left), "<<") => {
                        Some(literal((left.as_i64()? << part("right")?.as_i64()?).into()))
                    }
                    (Value::Number(left), "|") => {
                        // One that depends on the system is not among the defaults
                        let right = part("right").and_then(|right| right.as_i64());
                        Some(literal((left.as_i64()? | right.unwrap_or(0)).into()))
                    }
                    (left, "===") => Some(literal((left == part("right")?).into())),
                    _ => Some(Kind::Any.into()),
                }
            }
            "object" => Some(self.object(script, node)),
            "array" => {
                let items: Option<Vec<_>> = children(node)
                    .into_iter()
                    .map(|item| match item.kind() {
                        "spread_element" => match known(&self.spec(script, children(item)[0])?)? {
                            Value::Array(items) => Some(items),
                            _ => None,
                        },
                        _ => Some(vec![known(&self.spec(script, item)?)?]),
                    })
                    .collect();
                Some(match items {
                    Some(items) => literal(items.concat().into()),
                    None => Kind::List.into(),
                })
            }
            "as_expression" | "satisfies_expression" | "parenthesized_expression" => {
                self.spec(script, children(node)[0])
            }
            "ternary_expression" => {
                let part = |name| self.spec(script, node.child_by_field_name(name)?);
                let (first, second) = (part("consequence")?, part("alternative")?);
                (first.kind == second.kind).then(|| first.kind.into())
            }
            "call_expression" => {
                let arguments = children(node.child_by_field_name("arguments")?);
                match script.text(node.child_by_field_name("function")?) {
                    "Object.freeze" | "structuredClone" => self.spec(script, arguments[0]),
                    "Object.assign" => {
                        let mut merged = Spec::from(Kind::Object);
                        for argument in arguments {
                            if let Some(spec) = self.spec(script, argument) {
                                merged.options.extend(spec.options);
                            }
                        }
                        Some(merged)
                    }
                    "Services.prefs.getBoolPref"
                    | "Services.prefs.getIntPref"
                    | "Services.prefs.getStringPref" => self.spec(script, *arguments.get(1)?),
                    name if self.thorough => {
                        self.follow(script, name, &|script, node| self.spec(script, node))
                    }
                    _ => None,
                }
            }
            "identifier" | "shorthand_property_identifier" => {
                self.follow(script, script.text(node), &|script, node| {
                    self.spec(script, node)
                })
            }
            "member_expression" if script.text(node) == "AppConstants.platform" => {
                Some(literal("linux".into()))
            }
            "member_expression" => {
                let object = node.child_by_field_name("object")?;
                let member = script.text(node.child_by_field_name("property")?);
                self.follow(script, script.text(object), &|script, node| {
                    if node.kind() == "enum_declaration" {
                        let (_, value) = self
                            .members(script, node)
                            .into_iter()
                            .find(|(name, _)| name == member)?;
                        return Some(literal(value));
                    }
                    self.spec(script, node)?.options.remove(member)
                })
                .or_else(|| self.spec(script, object)?.options.remove(member))
            }
            _ => None,
        }
    }

    fn members(&self, script: &Script, node: Node) -> Vec<(String, Value)> {
        let mut next = 0;
        children(node.child_by_field_name("body").unwrap())
            .into_iter()
            .map(|member| match member.child_by_field_name("name") {
                Some(name) => {
                    let value = member.child_by_field_name("value").unwrap();
                    let value = self
                        .spec(script, value)
                        .and_then(|spec| known(&spec))
                        .unwrap_or_default();
                    next = value.as_i64().unwrap_or(next) + 1;
                    (script.text(name).to_owned(), value)
                }
                None => {
                    next += 1;
                    (script.text(member).to_owned(), json!(next - 1))
                }
            })
            .collect()
    }

    fn describe(&self, script: &Script, node: Node, spec: &mut Spec) {
        let choices = |values: Vec<Value>| {
            let choice = |value| Choice {
                value,
                caption: String::new(),
            };
            values.into_iter().map(choice).collect()
        };
        match node.kind() {
            "type_annotation" | "parenthesized_type" | "type_alias_declaration" => {
                if let Some(inner) = children(node).last() {
                    self.describe(script, *inner, spec);
                }
            }
            "predefined_type" => {
                spec.kind = match script.text(node) {
                    "boolean" => Kind::Boolean,
                    "number" => Kind::Number,
                    "string" => Kind::String,
                    _ => spec.kind,
                }
            }
            "array_type" => {
                let item = children(node)[0];
                spec.kind = match script.text(item) {
                    "string" => Kind::Strings,
                    _ => Kind::List,
                };
                if self.thorough && spec.kind == Kind::List {
                    spec.items = self.item(script, item);
                }
            }
            "generic_type" => {
                let arguments = node.child_by_field_name("type_arguments").map(children);
                match (
                    script.text(node.child_by_field_name("name").unwrap()),
                    arguments.as_deref(),
                ) {
                    ("Record", Some([_, item])) if self.thorough => {
                        spec.kind = Kind::Object;
                        spec.items = self.item(script, *item);
                    }
                    // `t.TypeOf<typeof codec>`
                    ("t.TypeOf", Some([query])) => {
                        self.decoded(script, children(*query)[0], spec);
                    }
                    _ => {}
                }
            }
            "union_type" => {
                let mut parts = Vec::new();
                flatten(node, &mut parts);
                parts.retain(|part| !matches!(script.text(*part), "null" | "undefined"));
                if let [part] = parts[..] {
                    return self.describe(script, part, spec);
                }
                let values: Option<Vec<_>> = parts
                    .iter()
                    .map(|part| {
                        let part = (part.kind() == "literal_type").then(|| children(*part)[0])?;
                        known(&self.spec(script, part)?).filter(|value| !value.is_null())
                    })
                    .collect();
                if let Some(values) = values {
                    spec.kind = literal(values[0].clone()).kind;
                    spec.values = choices(values);
                }
            }
            // `(typeof CHOICES.name)[number]`: one of the items of a list
            "lookup_type" => {
                let list = find(node, &|part| {
                    (part.kind() == "member_expression").then(|| self.spec(script, part))?
                });
                if let Some(Value::Array(items)) = list.and_then(|spec| spec.default) {
                    spec.values = choices(items);
                }
            }
            "type_identifier" => {
                let name = script.text(node);
                let found: Option<Spec> = self.follow(script, name, &|script, node| {
                    let mut spec = spec.clone();
                    self.describe(script, node, &mut spec);
                    Some(spec)
                });
                if let Some(found) = found {
                    *spec = found;
                }
            }
            "enum_declaration" => {
                let members = self.members(script, node);
                spec.names = names::clean(
                    "",
                    members.iter().map(|(name, value)| (name.as_str(), value)),
                );
                spec.values = choices(members.into_iter().map(|(_, value)| value).collect());
                spec.kind = if spec.names.is_empty() {
                    Kind::String
                } else {
                    Kind::Integer
                };
            }
            "interface_declaration" => {
                self.describe(script, node.child_by_field_name("body").unwrap(), spec)
            }
            "interface_body" | "object_type" => {
                let is_item = self.thorough && spec.kind == Kind::Any;
                if is_item {
                    spec.kind = Kind::Object;
                }
                for property in children(node) {
                    let part = |name| property.child_by_field_name(name);
                    let (Some(name), Some(kind)) = (part("name"), part("type")) else {
                        continue;
                    };
                    let Some(name) = self.key(script, name) else {
                        continue;
                    };
                    if is_item {
                        let text = script.text(property);
                        let option = Spec {
                            required: !text.contains("?:") && !text.contains("| null"),
                            ..Kind::Any.into()
                        };
                        spec.options.insert(name.clone(), option);
                    }
                    if let Some(option) = spec.options.get_mut(&name) {
                        self.describe(script, kind, option);
                    }
                }
            }
            _ => {}
        }
    }

    fn item(&self, script: &Script, node: Node) -> Option<Box<Spec>> {
        let mut item = Spec::from(Kind::Any);
        self.describe(script, node, &mut item);
        (item.kind != Kind::Any).then(|| Box::new(item))
    }

    fn decoded(&self, script: &Script, node: Node, spec: &mut Spec) {
        if node.kind() == "identifier" {
            let found = self.follow(script, script.text(node), &|script, node| {
                let mut spec = spec.clone();
                self.decoded(script, node, &mut spec);
                Some(spec)
            });
            *spec = found.unwrap_or_else(|| spec.clone());
            return;
        }
        let Some(function) = node.child_by_field_name("function") else {
            spec.kind = match script.text(node) {
                "t.boolean" => Kind::Boolean,
                "t.number" => Kind::Number,
                "t.string" => Kind::String,
                _ => spec.kind,
            };
            return;
        };
        let arguments = children(node.child_by_field_name("arguments").unwrap());
        let parts = || match arguments.first() {
            Some(list) if list.kind() == "array" => children(*list),
            _ => Vec::new(),
        };
        let inner = |node| {
            let mut inner = Spec::from(Kind::Any);
            self.decoded(script, node, &mut inner);
            inner
        };
        match script.text(function) {
            kind @ ("t.type" | "t.partial") => {
                spec.kind = Kind::Object;
                for pair in children(arguments[0]) {
                    let part = |name| pair.child_by_field_name(name);
                    let (Some(name), Some(value)) = (part("key"), part("value")) else {
                        continue;
                    };
                    let option = spec
                        .options
                        .entry(script.text(name).to_owned())
                        .or_insert(Kind::Any.into());
                    self.decoded(script, value, option);
                    option.required = kind == "t.type" && !script.text(value).contains("t.null");
                }
            }
            "t.intersection" => {
                for part in parts() {
                    self.decoded(script, part, spec);
                }
            }
            "t.union" => {
                let mut parts = parts();
                parts.retain(|part| !matches!(script.text(*part), "t.null" | "t.undefined"));
                if let [part] = parts[..] {
                    return self.decoded(script, part, spec);
                }
                spec.values = parts
                    .into_iter()
                    .flat_map(|part| inner(part).values)
                    .collect();
                spec.kind = Kind::String;
            }
            "t.literal" => {
                if let Some(value) = self
                    .spec(script, arguments[0])
                    .and_then(|spec| known(&spec))
                {
                    spec.kind = literal(value.clone()).kind;
                    let caption = String::new();
                    spec.values = vec![Choice { value, caption }];
                }
            }
            "t.array" => {
                let item = inner(arguments[0]);
                (spec.kind, spec.values) = match item.kind {
                    Kind::String => (Kind::Strings, item.values),
                    _ => {
                        spec.items = Some(Box::new(item));
                        (Kind::List, Vec::new())
                    }
                };
            }
            "t.record" => {
                spec.kind = Kind::Object;
                spec.items = Some(Box::new(inner(arguments[1])));
            }
            _ => {}
        }
    }

    fn assigned(&self, script: &Script, name: &str) -> Option<Spec> {
        let mut spec = Spec::from(Kind::Object);
        visit(script.tree.root_node(), &mut |node| {
            let mut read = || {
                let left = node.child_by_field_name("left")?;
                let object = left.child_by_field_name("object")?;
                let member = script.text(left.child_by_field_name("property")?);
                if script.text(object) == name && !spec.options.contains_key(member) {
                    let value = self.spec(script, node.child_by_field_name("right")?)?;
                    spec.options.insert(member.to_owned(), value);
                }
                Some(())
            };
            if node.kind() == "assignment_expression" {
                read();
            }
        });
        (!spec.options.is_empty()).then_some(spec)
    }

    pub fn settings(&self, path: &str, name: &str, kind: Option<&str>) -> Option<Spec> {
        let script = self.open(Path::new(path))?;
        let declared = script.declared(name);
        let mut spec = declared
            .and_then(|node| self.spec(&script, node))
            .filter(|spec| !spec.options.is_empty())
            .or_else(|| self.assigned(&script, name))?;
        let annotation = declared.and_then(|node| {
            let mut parent = node.parent()?;
            if parent.kind() != "return_statement" {
                return parent.child_by_field_name("type");
            }
            while parent.kind() != "function_declaration" {
                parent = parent.parent()?;
            }
            parent.child_by_field_name("return_type")
        });
        if let Some(kind) = kind {
            let found = self.follow(&script, kind, &|script, node| {
                let mut spec = spec.clone();
                self.describe(script, node, &mut spec);
                Some(spec)
            });
            spec = found?;
        } else if let Some(annotation) = annotation {
            self.describe(&script, annotation, &mut spec);
        }
        Some(spec)
    }
}

pub fn is_source(path: &str) -> bool {
    let skipped = Regex::new(
        r"(?i)(^|/)(tests?|vendor|third.party|npm|node_modules|codemirror|website|dist|e2e|scripts|_locales)/|webpack|\.(min|test|spec|d|config)\.",
    )
    .unwrap();
    (path.ends_with(".js") || path.ends_with(".ts")) && !skipped.is_match(path)
}

pub struct Candidate {
    pub path: String,
    pub object: String,
}

pub fn candidate(files: &BTreeMap<String, String>) -> Option<Candidate> {
    let named = Regex::new(r"(?i)^[\w$.]*(default|settings|options|pref|config)[\w$]*$").unwrap();
    let other = Regex::new(
        r"(?i)props|state|theme|colou?r|key|title|label|selector|normalizer|icon|container",
    )
    .unwrap();
    files
        .par_iter()
        .filter(|(path, _)| is_source(path))
        .flat_map_iter(|(path, text)| {
            let script = Script::parse(path, text.clone());
            let is_readable = text.len() < 200 * (text.lines().count() + 1);
            let fits = |name: &str| {
                name.starts_with("storage.")
                    || is_readable && named.is_match(name) && !other.is_match(name)
            };
            let mut found = Vec::new();
            visit(script.tree.root_node(), &mut |node| {
                found.extend(script.defaults(node).filter(|(name, _)| fits(name)));
            });
            let stores = if text.contains("storage.") { 2 } else { 1 };
            let candidate = |(object, count): (&str, usize)| {
                let weight = match object.to_lowercase() {
                    name if name.starts_with("storage.") => 6,
                    name if name.contains("default") => 4,
                    _ => 1,
                };
                let (path, object) = (path.clone(), object.to_owned());
                (count * weight * stores, Candidate { path, object })
            };
            found.into_iter().map(candidate).collect::<Vec<_>>()
        })
        .max_by_key(|(score, _)| *score)
        .map(|(_, candidate)| candidate)
}

fn flatten<'a>(node: Node<'a>, parts: &mut Vec<Node<'a>>) {
    for child in children(node) {
        if child.kind() == "union_type" {
            flatten(child, parts);
        } else {
            parts.push(child);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_codecs() {
        let text = r#"
            const zEntry = t.type({ key: t.string, url: t.union([t.string, t.null]) });
            const zConfig = t.intersection([
                t.type({ side: t.union([t.literal("left"), t.literal("right")]) }),
                t.partial({ width: t.number, entries: t.array(zEntry) }),
            ]);
            type Config = t.TypeOf<typeof zConfig>;
            function defaults(dark: boolean = true): Config {
                return { side: "left", isDark: dark === true };
            }
        "#;
        let fetch = |path: &str| Ok((path == "config.ts").then(|| text.to_owned()));
        let scripts = Scripts {
            thorough: true,
            ..Scripts::new(&fetch)
        };
        let options = scripts
            .settings("config.ts", "defaults", None)
            .unwrap()
            .options;
        assert_eq!(options["side"].default, Some("left".into()));
        assert_eq!(options["side"].values.len(), 2);
        assert_eq!(options["isDark"].default, Some(true.into()));
        assert_eq!(options["width"].kind, Kind::Number);
        let entry = &options["entries"].items.as_ref().unwrap().options;
        assert!(entry["key"].required && !entry["url"].required);
    }
}
