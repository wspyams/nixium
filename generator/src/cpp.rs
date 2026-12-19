use std::collections::{BTreeMap, HashSet};

use tree_sitter::{Node, Parser, Tree};

use crate::preprocess::preprocess;

pub struct Source {
    text: String,
    tree: Tree,
}

fn children<'a>(node: Node<'a>) -> Vec<Node<'a>> {
    node.named_children(&mut node.walk())
        .filter(|child| child.kind() != "comment")
        .collect()
}

fn visit<'a>(node: Node<'a>, pick: &mut impl FnMut(Node<'a>)) {
    pick(node);
    for child in children(node) {
        visit(child, pick);
    }
}

impl Source {
    pub fn parse(source: &str, disabled: &HashSet<String>) -> Self {
        let text = preprocess(source, disabled);
        let mut parser = Parser::new();
        parser
            .set_language(&tree_sitter_cpp::LANGUAGE.into())
            .unwrap();
        let tree = parser.parse(&text, None).unwrap();
        Self { text, tree }
    }

    fn code(&self, node: Node) -> String {
        self.text[node.byte_range()].split_whitespace().collect()
    }

    fn select<'a, T>(&'a self, mut pick: impl FnMut(Node<'a>) -> Option<T>) -> Vec<T> {
        let mut found = Vec::new();
        visit(self.tree.root_node(), &mut |node| found.extend(pick(node)));
        found
    }

    pub fn includes(&self) -> Vec<String> {
        self.select(|node| {
            let path =
                (node.kind() == "preproc_include").then(|| node.child_by_field_name("path"))??;
            Some(
                self.code(path)
                    .strip_prefix('"')?
                    .strip_suffix('"')?
                    .to_owned(),
            )
        })
    }

    pub fn strings(&self) -> BTreeMap<String, String> {
        let constant = |node: Node| {
            let value = match node.kind() {
                "init_declarator" => node.child_by_field_name("value")?,
                "field_declaration" => node.child_by_field_name("default_value")?,
                _ => return None,
            };
            let literals = match value.kind() {
                "string_literal" => vec![value],
                "concatenated_string" => children(value),
                _ => return None,
            };
            let mut name = node.child_by_field_name("declarator")?;
            while matches!(name.kind(), "array_declarator" | "pointer_declarator") {
                name = name.child_by_field_name("declarator")?;
            }
            let mut path = self.scopes(node);
            path.push(self.code(name));
            let content = literals
                .into_iter()
                .flat_map(children)
                .map(|part| &self.text[part.byte_range()]);
            Some((path.join("::"), content.collect()))
        };
        self.select(constant).into_iter().collect()
    }

    fn scopes(&self, node: Node) -> Vec<String> {
        let mut names = Vec::new();
        let mut parent = node.parent();
        while let Some(node) = parent {
            if matches!(
                node.kind(),
                "namespace_definition" | "class_specifier" | "struct_specifier"
            ) {
                names.extend(node.child_by_field_name("name").map(|name| self.code(name)));
            }
            parent = node.parent();
        }
        names.reverse();
        names
    }

    /// The entries of maps, from (*map)[key] = value and from {key, value}
    pub fn entries(&self) -> Vec<(String, String)> {
        self.select(|node| match node.kind() {
            "assignment_expression" => {
                let left = node.child_by_field_name("left")?;
                let key = children(left.child_by_field_name("indices")?)
                    .first()
                    .copied()?;
                Some((
                    self.code(key),
                    self.code(node.child_by_field_name("right")?),
                ))
            }
            "initializer_list" => match children(node)[..] {
                [key, value] => Some((self.code(key), self.code(value))),
                _ => None,
            },
            _ => None,
        })
    }

    pub fn rows(&self, variable: &str) -> Vec<Vec<String>> {
        let tables = self.select(|node| {
            let name = (node.kind() == "init_declarator")
                .then(|| node.child_by_field_name("declarator"))??;
            (self.code(name) == variable).then(|| node.child_by_field_name("value"))?
        });
        let mut rows = Vec::new();
        for table in tables {
            visit(table, &mut |node| {
                let cells = children(node);
                if node.kind() == "initializer_list"
                    && cells.iter().all(|cell| cell.kind() != "initializer_list")
                {
                    rows.push(cells.into_iter().map(|cell| self.code(cell)).collect());
                }
            });
        }
        rows
    }
}

/// The value of a literal or of a constant, from the one whose qualified name shares the most with the reference
pub fn resolve(reference: &str, strings: &BTreeMap<String, String>) -> Option<String> {
    if reference.starts_with('"') {
        return Some(reference.replace('"', ""));
    }
    let shared = |name: &str| {
        name.rsplit("::")
            .zip(reference.rsplit("::"))
            .take_while(|(a, b)| a == b)
            .count()
    };
    let (name, value) = strings.iter().max_by_key(|(name, _)| shared(name))?;
    (shared(name) > 0).then(|| value.clone())
}
