# Contributing

## Issues

Search the [open issues](https://github.com/wspyams/nixium/issues) first. For a bug, include:

- the browser and its version
- your system, and whether you use NixOS, nix-darwin, Home Manager or hjem
- the smallest configuration that shows the problem
- what you expected, and what happened, with the full error message

## Changes

Format and check your change before you open a pull request:

```sh
nix fmt
nix flake check ./dev
```

The checks of a pull request leave out what it cannot affect. To see what is left, and what your change means for users:

```sh
nix run ./dev#plan -- origin/main
nix run ./dev#compare -- origin/main
```

Do not edit `data/` by hand. It is generated, on `x86_64-linux` only:

```sh
nix run ./dev#catalog -- waterfox # only for the newest Waterfox
nix run .#generate
```

## Extensions

An extension that is missing gets a name with one command. `<name>` is the last part of its address at addons.mozilla.org:

```sh
nix run ./dev#catalog -- add <name>
```

This adds a line to [`data/extensions.json`](data/extensions.json). If the name is a common word that others could mean too, change it to a longer one, such as `timer-by-karl`. If it has no `chromium`, add the ID of the Chrome Web Store when the website or repository of the extension links to it, and say in the pull request where. An ID decides what runs in a browser: names and IDs that are already there only change with the label `extension-ids`, which a maintainer sets after a look at both, and again after every push.

To also give an extension settings, write a file for it in [`extensions`](extensions). [`definition.nix`](modules/common/definition.nix) explains what it can have.

1. Run `nix run .#extension -- <name>` in `extensions`, with its name at addons.mozilla.org or its GitHub repository. Keep the IDs of its line in `data/extensions.json`, and remove that line.
2. Look into its source for where the settings are and what fills in those that are missing. List what is a counter or a state in `omit`.
3. Describe the settings that need it in `descriptions`, in your own words. Do not copy text from the extension, and never offer a password or token.
4. Run the command again with your file, and add the `.json` file it writes.
5. Run `git add` for both files, and then `nix build ./dev#extension-<name> --print-build-logs`. It gives every setting another value in Firefox, and fails if the extension resets one, never reads it or reports an error. List those in `omit`. If a setting needs a certain value, add it to [`settings.nix`](dev/extensions/settings.nix).

`nix build ./dev#extensions --keep-going` tries all of them.

## Changelog and versions

A pull request that changes something for users adds a line under "Unreleased" in [`CHANGELOG.md`](CHANGELOG.md). Updates of browsers and extensions need none, a release lists their pull requests by itself.

Versions are `0.<minor>.<patch>` until the options are stable:

- **minor:** new features, and whatever can break a configuration that worked. Start the line of the latter with **Breaking:** and say what to change.
- **patch:** only fixes and updates.

The unsafe modules are alpha and can change in any version.

To release, a maintainer merges a pull request that gives "Unreleased" the version and date, such as `## 0.2.0 - 2027-01-31`, with an empty "Unreleased" above it. A tag on that commit then makes the release:

```sh
git tag v0.2.0 <commit>
git push origin v0.2.0
```

## Commits and pull requests

- Keep each commit to one purpose, with a short message that starts with the part it changes, such as `modules: support nix-darwin`.
- Say in the pull request what changes and why.
- A pull request needs passing checks, one approval and all review threads resolved. It is squashed or rebased.
