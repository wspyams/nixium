use std::collections::BTreeMap;

use anyhow::{Result, anyhow};
use serde::Deserialize;
use serde_json::{Value, json};

use crate::net;

#[derive(Deserialize)]
struct Release {
    tag_name: String,
    draft: bool,
    prerelease: bool,
}

fn parts(version: &str) -> Option<Vec<u32>> {
    version.split('.').map(|part| part.parse().ok()).collect()
}

fn newest_of(releases: Vec<Release>) -> Option<String> {
    releases
        .into_iter()
        .filter(|release| !release.draft && !release.prerelease)
        .filter_map(|release| Some((parts(&release.tag_name)?, release.tag_name)))
        .max()
        .map(|(_, version)| version)
}

pub fn newest() -> Result<Value> {
    let releases = net::get("https://api.github.com/repos/BrowserWorks/Waterfox/releases")?;
    let version = newest_of(serde_json::from_slice(&releases)?)
        .ok_or_else(|| anyhow!("Waterfox has no release"))?;
    let sums = [
        ("x86_64-linux", "Linux_x86_64"),
        ("aarch64-linux", "Linux_aarch64"),
    ]
    .into_iter()
    .map(|(system, directory)| {
        let url = format!(
            "https://cdn.waterfox.com/waterfox/releases/{version}/{directory}/waterfox-{version}.tar.bz2.sha512"
        );
        let text = String::from_utf8(net::get(&url)?)?;
        let sum = text.split_whitespace().next().unwrap_or_default().to_owned();
        Ok((system, sum))
    })
    .collect::<Result<BTreeMap<_, _>>>()?;
    Ok(json!({ "sha512": sums, "version": version }))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn takes_the_newest_final_release() {
        let release = |tag: &str, prerelease| Release {
            tag_name: tag.to_owned(),
            draft: false,
            prerelease,
        };
        let releases = vec![
            release("6.6.17", false),
            release("6.7.10", false),
            release("6.7.9", false),
            release("6.8.0-beta.1", false),
            release("6.8.0", true),
        ];
        assert_eq!(newest_of(releases).unwrap(), "6.7.10");
    }
}
