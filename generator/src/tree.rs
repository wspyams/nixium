use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use anyhow::Result;
use rayon::prelude::*;

use crate::net;

pub struct Tree {
    pub chromium: String,
    pub brave: Option<String>,

    pub patches: Option<PathBuf>,
    pub overlay: Option<PathBuf>,
}

impl Tree {
    fn fetch(&self, path: &str) -> Result<Option<String>> {
        if let Some(file) = self
            .overlay
            .as_ref()
            .map(|overlay| overlay.join(path))
            .filter(|file| file.is_file())
        {
            return Ok(Some(fs::read_to_string(file)?));
        }
        let url = match (&self.brave, path.strip_prefix("brave/")) {
            (Some(version), Some(path)) => {
                format!("https://raw.githubusercontent.com/brave/brave-core/v{version}/{path}")
            }
            _ => format!(
                "https://raw.githubusercontent.com/chromium/chromium/{}/{path}",
                self.chromium
            ),
        };
        net::find(&url)
    }

    /// Brave's file in place of one of Chromium
    pub fn shadow(&self, path: &str) -> Option<String> {
        (self.brave.is_some() && !path.starts_with("brave/"))
            .then(|| format!("brave/chromium_src/{path}"))
    }

    pub fn read(&self, paths: &[String]) -> Result<BTreeMap<String, String>> {
        let files = paths
            .par_iter()
            .map(|path| Ok(self.fetch(path)?.map(|content| (path.clone(), content))))
            .collect::<Result<Vec<_>>>()?;
        let files = files.into_iter().flatten().collect();
        match &self.patches {
            Some(patches) => patch(files, paths, patches),
            None => Ok(files),
        }
    }
}

fn patch(
    files: BTreeMap<String, String>,
    paths: &[String],
    patches: &Path,
) -> Result<BTreeMap<String, String>> {
    let directory = tempfile::tempdir()?;
    for (path, content) in files {
        let file = directory.path().join(path);
        fs::create_dir_all(file.parent().unwrap())?;
        fs::write(file, content)?;
    }
    let series = fs::read_to_string(patches.join("series"))?;
    let series = series
        .lines()
        .filter_map(|line| line.split('#').next().map(str::trim))
        .filter(|line| !line.is_empty())
        .map(|line| patches.join(line));
    let status = Command::new("git")
        .arg("apply")
        .args(paths.iter().map(|path| format!("--include={path}")))
        .args(series)
        .current_dir(&directory)
        .status()?;
    assert!(status.success());

    let mut patched = BTreeMap::new();
    for path in paths {
        let file = directory.path().join(path);
        if file.is_file() {
            patched.insert(path.clone(), fs::read_to_string(file)?);
        }
    }
    Ok(patched)
}
