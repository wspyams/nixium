use std::io::{self, Read};
use std::path::Path;
use std::process::Command;
use std::sync::LazyLock;
use std::thread;
use std::time::Duration;

use anyhow::{Result, ensure};
use ureq::Body;
use ureq::http::Response;

static AGENT: LazyLock<ureq::Agent> = LazyLock::new(ureq::Agent::new_with_defaults);

/// Asks again when the server has a problem, which is often over soon
fn call(url: &str) -> Result<Response<Body>, ureq::Error> {
    match AGENT.get(url).call() {
        Err(ureq::Error::StatusCode(500..)) => {
            thread::sleep(Duration::from_secs(20));
            AGENT.get(url).call()
        }
        response => response,
    }
}

pub fn get(url: &str) -> Result<Vec<u8>> {
    let mut content = Vec::new();
    call(url)?
        .body_mut()
        .as_reader()
        .read_to_end(&mut content)?;
    Ok(content)
}

pub fn find(url: &str) -> Result<Option<String>> {
    match call(url) {
        Err(ureq::Error::StatusCode(404)) => Ok(None),
        response => Ok(Some(io::read_to_string(response?.body_mut().as_reader())?)),
    }
}

pub fn clone(repository: &str, tag: &str, directory: &Path) -> Result<()> {
    let url = format!("https://github.com/{repository}");
    let status = Command::new("git")
        .args([
            "-c",
            "advice.detachedHead=false",
            "clone",
            "--quiet",
            "--depth=1",
        ])
        .args([
            "--recurse-submodules",
            "--shallow-submodules",
            "--branch",
            tag,
            &url,
        ])
        .arg(directory)
        .status()?;
    assert!(status.success());
    Ok(())
}

pub fn output(command: &mut Command) -> Result<Vec<u8>> {
    let output = command.output()?;
    let error = String::from_utf8_lossy(&output.stderr);
    ensure!(output.status.success(), "{error}");
    Ok(output.stdout)
}
