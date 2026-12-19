use std::collections::HashSet;

use tree_sitter::{Node, Parser};

/// Discard misc platforms
const OTHER_SYSTEMS: [&str; 10] = [
    "ANDROID",
    "IS_ANDROID",
    "IS_CHROMEOS",
    "IS_FUCHSIA",
    "IS_IOS",
    "IS_MAC",
    "IS_WIN",
    "WIN32",
    "_WIN32",
    "__APPLE__",
];

struct Conditions<'a> {
    parser: Parser,
    disabled: &'a HashSet<String>,
}

impl Conditions<'_> {
    fn is_on(&self, name: &str) -> bool {
        !OTHER_SYSTEMS.contains(&name) && !self.disabled.contains(name)
    }

    fn holds(&mut self, condition: &str) -> bool {
        let source = format!("#if {condition}\n#endif\n");
        let tree = self.parser.parse(&source, None).unwrap();
        let block = tree.root_node().named_child(0).unwrap();
        self.evaluate(block.child_by_field_name("condition").unwrap(), &source)
    }

    fn evaluate(&self, node: Node, source: &str) -> bool {
        let text = |node: Node| {
            source[node.byte_range()]
                .trim_matches(['(', ')', ' '])
                .to_owned()
        };
        let field = |name| self.evaluate(node.child_by_field_name(name).unwrap(), source);
        match node.kind() {
            "parenthesized_expression" => self.evaluate(node.named_child(0).unwrap(), source),
            "unary_expression" => !field("argument"),
            "binary_expression" => {
                match text(node.child_by_field_name("operator").unwrap()).as_str() {
                    "&&" => field("left") && field("right"),
                    "||" => field("left") || field("right"),
                    _ => true,
                }
            }
            "call_expression" | "preproc_call_expression" => {
                self.is_on(&text(node.child_by_field_name("arguments").unwrap()))
            }
            "preproc_defined" => self.is_on(&text(node.named_child(0).unwrap())),
            _ => true,
        }
    }
}

struct Branch {
    active: bool,
    /// One of the branches so far was active, or the whole block is inactive
    done: bool,
}

/// The source without what is not for Linux. `disabled` are more build flags that are off
pub fn preprocess(source: &str, disabled: &HashSet<String>) -> String {
    let mut parser = Parser::new();
    parser
        .set_language(&tree_sitter_cpp::LANGUAGE.into())
        .unwrap();
    let mut conditions = Conditions { parser, disabled };

    let mut result = String::with_capacity(source.len());
    let mut branches: Vec<Branch> = Vec::new();
    let mut lines = source.lines();
    while let Some(line) = lines.next() {
        let active = branches.last().is_none_or(|branch| branch.active);
        let Some(directive) = line.trim_start().strip_prefix('#') else {
            if active {
                result.push_str(line);
            }
            result.push('\n');
            continue;
        };

        let mut directive = directive.trim().to_owned();
        while directive.ends_with('\\') {
            directive.pop();
            directive.push_str(lines.next().unwrap());
        }
        let directive = directive.split("//").next().unwrap().trim();
        let (keyword, condition) = directive
            .split_once(|character: char| !character.is_alphanumeric())
            .map_or((directive, String::new()), |(keyword, _)| {
                (keyword, directive[keyword.len()..].trim().to_owned())
            });
        match keyword {
            "if" | "ifdef" | "ifndef" => {
                let holds = active
                    && match keyword {
                        "if" => conditions.holds(&condition),
                        "ifdef" => conditions.is_on(&condition),
                        // Guards against a second include
                        _ => true,
                    };
                branches.push(Branch {
                    active: holds,
                    done: holds || !active,
                });
            }
            "elif" | "else" => {
                let branch = branches.last_mut().unwrap();
                branch.active = !branch.done && (keyword == "else" || conditions.holds(&condition));
                branch.done |= branch.active;
            }
            "endif" => {
                branches.pop();
            }
            "include" if active => result.push_str(line),
            _ => {}
        }
        result.push('\n');
    }
    result
}
