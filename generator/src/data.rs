//! Reads a Nix file that holds nothing but data. The file of a stranger is never evaluated, so it
//! cannot read files, use the network or say one thing here and another elsewhere

use anyhow::{Result, anyhow, bail, ensure};
use serde_json::{Map, Value, json};

/// How deep sets and lists can be, far more than a definition needs
const DEEPEST: usize = 50;
/// What fits into an argument of a program
const LARGEST: usize = 100_000;

struct Reader<'a> {
    text: &'a str,
}

pub fn read(text: &str) -> Result<Value> {
    ensure!(text.len() <= LARGEST, "it is larger than {LARGEST} bytes");
    // Nix also ends a line at `\r`, so a comment could hide something here that Nix reads
    let is_odd = |character: char| character.is_control() && !"\n\t".contains(character);
    ensure!(!text.contains(is_odd), "it has control characters");
    let mut reader = Reader { text };
    let value = reader.value(0).and_then(|value| {
        reader.skip()?;
        ensure!(reader.text.is_empty(), "there is something after the end");
        Ok(value)
    });
    value.map_err(|error| {
        let line = text[..text.len() - reader.text.len()].matches('\n').count() + 1;
        anyhow!("line {line}: {error}. Only plain data can be there")
    })
}

fn insert(set: &mut Map<String, Value>, path: &[String], value: Value) -> Result<()> {
    let (key, rest) = path.split_first().unwrap();
    if rest.is_empty() {
        ensure!(
            set.insert(key.clone(), value).is_none(),
            "{key} is there twice"
        );
        return Ok(());
    }
    match set.entry(key).or_insert_with(|| json!({})) {
        Value::Object(inner) => insert(inner, rest, value),
        _ => bail!("{key} is there twice"),
    }
}

impl<'a> Reader<'a> {
    fn skip(&mut self) -> Result<()> {
        loop {
            self.text = self.text.trim_start_matches([' ', '\t', '\n']);
            if self.text.starts_with('#') {
                self.text = self.text.find('\n').map_or("", |end| &self.text[end..]);
            } else if let Some(comment) = self.text.strip_prefix("/*") {
                let end = comment
                    .find("*/")
                    .ok_or_else(|| anyhow!("a comment has no end"))?;
                self.text = &comment[end + 2..];
            } else {
                return Ok(());
            }
        }
    }

    fn eat(&mut self, token: &str) -> Result<bool> {
        self.skip()?;
        let rest = self.text.strip_prefix(token);
        self.text = rest.unwrap_or(self.text);
        Ok(rest.is_some())
    }

    fn expect(&mut self, token: &str) -> Result<()> {
        ensure!(self.eat(token)?, "`{token}` is missing");
        Ok(())
    }

    fn word(&mut self) -> &'a str {
        let is_part =
            |character: char| character.is_ascii_alphanumeric() || "_-'".contains(character);
        let (word, rest) = self
            .text
            .split_at(self.text.find(|c| !is_part(c)).unwrap_or(self.text.len()));
        self.text = rest;
        word
    }

    fn value(&mut self, depth: usize) -> Result<Value> {
        ensure!(depth <= DEEPEST, "this is nested too deeply");
        if self.eat("{")? {
            let mut set = Map::new();
            while !self.eat("}")? {
                let mut path = vec![self.key()?];
                while self.eat(".")? {
                    path.push(self.key()?);
                }
                self.expect("=")?;
                let value = self.value(depth + path.len())?;
                insert(&mut set, &path, value)?;
                self.expect(";")?;
            }
            return Ok(set.into());
        }
        if self.eat("[")? {
            let mut list = Vec::new();
            while !self.eat("]")? {
                // `[ -1 ]` is an error in Nix
                ensure!(!self.eat("-")?, "a list has a negative number");
                list.push(self.value(depth + 1)?);
                ensure!(
                    self.text.starts_with([' ', '\t', '\n', ']']),
                    "there is no space after a value in a list"
                );
            }
            return Ok(list.into());
        }
        if self.eat("''")? {
            return Ok(self.indented()?.into());
        }
        if self.eat("\"")? {
            return Ok(self.string()?.into());
        }
        let is_negative = self.eat("-")?;
        self.skip()?;
        let word = self.word();
        if word.starts_with(|first: char| first.is_ascii_digit()) {
            return self.number(word, is_negative);
        }
        match word {
            "true" if !is_negative => Ok(json!(true)),
            "false" if !is_negative => Ok(json!(false)),
            "null" if !is_negative => Ok(Value::Null),
            _ => bail!("`{word}` is not a value"),
        }
    }

    /// Only digits, because `1e5` is something else in Nix
    fn number(&mut self, word: &str, is_negative: bool) -> Result<Value> {
        let rest = self.text.strip_prefix('.');
        self.text = rest.unwrap_or(self.text);
        let fraction = rest.map(|_| self.word());
        let is_plain =
            |part: &str| !part.is_empty() && part.bytes().all(|byte| byte.is_ascii_digit());
        let starts = word == "0" || !word.starts_with('0');
        ensure!(
            starts && is_plain(word) && fraction.is_none_or(is_plain),
            "`{word}` is not a number"
        );
        Ok(match fraction {
            Some(fraction) => {
                let number: f64 = format!("{word}.{fraction}").parse()?;
                json!(if is_negative { -number } else { number })
            }
            None => {
                let number: i64 = word.parse()?;
                json!(if is_negative { -number } else { number })
            }
        })
    }

    fn key(&mut self) -> Result<String> {
        let key = self.name()?;
        // `_secret` would let the browser read a file
        ensure!(
            !["_module", "_secret", "_type", "outPath"].contains(&&*key) && !key.starts_with("__"),
            "`{key}` has a meaning for Nix"
        );
        Ok(key)
    }

    fn name(&mut self) -> Result<String> {
        if self.eat("\"")? {
            return self.string();
        }
        let word = self.word();
        let starts = word.starts_with(|first: char| first.is_ascii_alphabetic() || first == '_');
        let is_keyword = [
            "assert", "else", "if", "in", "inherit", "let", "or", "rec", "then", "with",
        ]
        .contains(&word);
        ensure!(starts && !is_keyword, "`{word}` is not a name");
        Ok(word.to_owned())
    }

    fn string(&mut self) -> Result<String> {
        let mut result = String::new();
        let mut characters = self.text.char_indices();
        while let Some((at, character)) = characters.next() {
            match character {
                '"' => {
                    self.text = &self.text[at + 1..];
                    return Ok(result);
                }
                '$' if self.text[at..].starts_with("${") => bail!("a string has `${{`"),
                '\\' => match characters.next() {
                    Some((_, 'n')) => result.push('\n'),
                    Some((_, 't')) => result.push('\t'),
                    Some((_, 'r')) => result.push('\r'),
                    Some((_, other)) => result.push(other),
                    None => break,
                },
                other => result.push(other),
            }
        }
        bail!("a string has no end")
    }

    fn indented(&mut self) -> Result<String> {
        let end = self
            .text
            .find("''")
            .ok_or_else(|| anyhow!("a string has no end"))?;
        let (text, rest) = (&self.text[..end], &self.text[end + 2..]);
        ensure!(!text.contains("${"), "a string has `${{`");
        ensure!(!text.contains('\t'), "a string is indented with tabs");
        ensure!(
            !rest.starts_with(['\'', '$', '\\']),
            "a string has `''` in it"
        );
        self.text = rest;

        let indentation = |line: &str| line.len() - line.trim_start_matches(' ').len();
        let shared = text
            .split('\n')
            .filter(|line| !line.trim_matches(' ').is_empty())
            .map(indentation)
            .min()
            .unwrap_or(usize::MAX);
        let mut lines: Vec<_> = text
            .split('\n')
            .map(|line| line.get(shared..).unwrap_or_default())
            .collect();
        if text
            .split('\n')
            .next()
            .is_some_and(|line| line.trim_matches(' ').is_empty())
        {
            lines.remove(0);
        }
        if let Some(last) = lines.last_mut()
            && last.trim_matches(' ').is_empty()
        {
            *last = "";
        }
        Ok(lines.join("\n"))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_data() {
        let text = r#"
            # A comment
            {
              name = "Żółć \"a\" \${b}"; /* another */
              ids.chromium = "a";
              ids = "never";
            }
        "#;
        assert!(read(text).is_err());
        let text = "{ a.b = 1; a.\"c.d\" = [ true null 1.5 ]; g = -1; e-f = ''\n  one\n    two\n\n  three\n''; }";
        let expected = json!({
            "a": { "b": 1, "c.d": [true, null, 1.5] },
            "g": -1,
            "e-f": "one\n  two\n\nthree\n",
        });
        assert_eq!(read(text).unwrap(), expected);
        assert_eq!(
            read("{ a = \"\\${b}\\n\"; }").unwrap(),
            json!({ "a": "${b}\n" })
        );
    }

    #[test]
    fn refuses_code() {
        for value in [
            "if true then 1 else 2",
            "(1)",
            "builtins.currentSystem",
            "import ./other.nix",
            "./file",
            "<nixpkgs>",
            "https://example.org",
            "\"${builtins.readFile /etc/hostname}\"",
            "''${builtins.readFile /etc/hostname}''",
            "''''${\"a\"}''",
            "1 + 1",
            "x: x",
            "rec { a = 1; }",
            "[ 1 ] ++ [ 2 ]",
            "builtins.fetchTree { type = \"path\"; path = \"/etc\"; }",
        ] {
            assert!(read(&format!("{{ a = {value}; }}")).is_err(), "{value}");
        }
        for text in [
            "{ inherit a; }",
            "let a = 1; in { }",
            "{ }: { }",
            "{ a = 1; } // { }",
            "{ ${\"a\"} = 1; }",
        ] {
            assert!(read(text).is_err(), "{text}");
        }
    }

    #[test]
    fn refuses_what_nix_reads_differently() {
        for text in [
            "# a\r{ a = 1; } #\n{ a = 2; }",
            "{ a = 1; }\r\n",
            "{ a = \"\0\"; }",
            "{\u{a0}a = 1; }",
            "\u{feff}{ }",
            "{ a = 1e5; }",
            "{ a = 01; }",
            "{ a = 9223372036854775808; }",
            "{ a = [ -1 ]; }",
            "{ or = 1; }",
            "{ _module.check = false; }",
            "{ fixed.local.a._secret = \"/etc/passwd\"; }",
            "{ a = { \"_type\" = \"if\"; }; }",
            "{ __functor = 1; }",
        ] {
            assert!(read(text).is_err(), "{text:?}");
        }
        assert!(read(&"[".repeat(90_000)).is_err());
        assert!(read(&format!("{{ {}a = 1; }}", "a.".repeat(40_000))).is_err());
        assert!(read(&" ".repeat(3_000_000)).is_err());
    }

    /// Puts pieces of code together by chance, and lets Nix read what is accepted here
    #[test]
    fn agrees_with_nix() {
        const PIECES: [&str; 61] = [
            "{",
            "}",
            "[",
            "]",
            "a",
            "b",
            "a.b",
            "or",
            "rec",
            "inherit",
            "=",
            "= 1;",
            ";",
            ".",
            " ",
            "\n",
            "  ",
            "\t",
            "#",
            "# x\n",
            "/*",
            "*/",
            "/**/",
            "/* * / */",
            "\"",
            "\\",
            "\\n",
            "\\\"",
            "\\${",
            "$",
            "$$",
            "${",
            "''",
            "'",
            "'''",
            "''$",
            "ż",
            "\u{a0}",
            "\u{2028}",
            "\r",
            "\0",
            "0",
            "1",
            "-1",
            "1.5",
            "0.0",
            "1.",
            ".5",
            "1e5",
            "007",
            "-",
            "true",
            "null",
            "false",
            "\"x\"",
            "''\n  x\n    y\n  ''",
            "x",
            "~",
            "/",
            "<",
            "\n   ",
        ];
        const FORMS: [(&str, &str); 6] = [
            ("{ a = ", "; }"),
            ("{ a = \"", "\"; }"),
            ("{ a = ''", "''; }"),
            ("{ a = [ ", " ]; }"),
            ("{ ", " = 1; }"),
            ("", "{ a = 1; }"),
        ];
        let mut state = 1u64;
        let mut choose = |count: usize| {
            state = state
                .wrapping_mul(6_364_136_223_846_793_005)
                .wrapping_add(1);
            (state >> 33) as usize % count
        };
        let directory = tempfile::tempdir().unwrap();
        let mut accepted = Vec::new();
        for _ in 0..20_000 {
            let (start, end) = FORMS[choose(FORMS.len())];
            let middle: String = (0..choose(7))
                .map(|_| PIECES[choose(PIECES.len())])
                .collect();
            let text = format!("{start}{middle}{end}");
            if let Ok(value) = read(&text) {
                let file = directory.path().join(format!("{}.nix", accepted.len()));
                std::fs::write(file, &text).unwrap();
                accepted.push((text, value));
            }
        }
        assert!(accepted.len() > 1000, "{}", accepted.len());
        let expression = format!(
            "{{ argument }}: builtins.genList (n: import (/. + argument + \"/${{toString n}}.nix\")) {}",
            accepted.len()
        );
        let path = directory.path().to_str().unwrap();
        let found = crate::extensions::nix(&expression, path).unwrap();
        for ((text, value), found) in accepted.iter().zip(found.as_array().unwrap()) {
            assert_eq!(value, found, "{text:?}");
        }
    }
}
