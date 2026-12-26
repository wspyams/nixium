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

Do not edit `data/` by hand. It is generated, on `x86_64-linux` only:

```sh
nix run .#generate
```

## Commits and pull requests

- Keep each commit to one purpose, with a short message that starts with the part it changes, such as `modules: support nix-darwin`.
- Say in the pull request what changes and why.
- A pull request needs passing checks, one approval and all review threads resolved. It is squashed or rebased.
