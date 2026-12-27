<h1 align="center">nixium</h1>

<p align="center">
  Configure browsers completely declaratively, with NixOS, nix-darwin, Home Manager or hjem.
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="docs/browsers.md">Browsers</a> ·
  <a href="docs/features.md">Features</a> ·
  <a href="docs/extensions.md">Extensions</a> ·
  <a href="docs/websites.md">Websites</a> ·
  <a href="CONTRIBUTING.md">Contributing</a>
</p>

```nix
{
  programs.nixium.helium = {
    enable = true;
    layout = "vertical";
    autofill.passwords = false;
    extensions.keepassxc-browser = {
      enable = true;
      pinned = true;
    };
  };
}
```

> [!WARNING]
> nixium changes files in your browser profile, and a bug could lose data in it. Back up the profile first: `chrome://version` in Chrome, or `about:profiles` in Firefox, shows where it is.

## Browsers

| Based on | Browsers |
| --- | --- |
| Chromium | Chromium, ungoogled-chromium, Google Chrome, Brave, Helium, Vivaldi, Microsoft Edge |
| Firefox | Firefox, LibreWolf, Zen, Floorp, Waterfox |

[Browsers](docs/browsers.md) has an example for each, also for beta and developer versions.

## What you can set

- [Settings, profiles, bookmarks, search engines, containers and style sheets](docs/features.md)
- [Extensions with their settings](docs/extensions.md), more than 1,700 of them by name
- [Cookies and other data of websites](docs/websites.md)

Passwords and tokens can come from files, such as those of agenix.

## Install

Add the input to your `flake.nix`:

```nix
{
  inputs.nixium.url = "github:wspyams/nixium";
}
```

This follows `main`. To stay at a [version](CHANGELOG.md), add it to the URL, such as `github:wspyams/nixium/v0.1.0`.

Save the example above as `browser.nix`. Then import it with the module of your system, which needs `inputs` in its `specialArgs`:

<details open>
<summary><strong>NixOS</strong></summary>

```nix
{ inputs, ... }:
{
  imports = [
    inputs.nixium.nixosModules.default
    ./browser.nix
  ];
}
```

</details>

<details>
<summary><strong>nix-darwin</strong></summary>

```nix
{ inputs, ... }:
{
  imports = [
    inputs.nixium.darwinModules.default
    ./browser.nix
  ];
  system.primaryUser = "sam";
}
```

</details>

<details>
<summary><strong>Home Manager</strong></summary>

```nix
{ inputs, ... }:
{
  imports = [ inputs.nixium.nixosModules.default ]; # darwinModules on macOS

  home-manager.users.sam.imports = [
    inputs.nixium.homeModules.default
    ./browser.nix
  ];
}
```

The system applies the policies of Chromium browsers, to the whole machine. With `homeModules.default` alone, they do nothing and give a warning.

</details>

<details>
<summary><strong>hjem</strong></summary>

```nix
{ inputs, ... }:
{
  imports = [ inputs.nixium.nixosModules.default ]; # darwinModules on macOS

  hjem.extraModules = [ inputs.nixium.hjemModules.default ];
  hjem.users.sam.imports = [ ./browser.nix ];
}
```

The system applies the policies of Chromium browsers, to the whole machine. Set `nixpkgs.config` there too.

</details>

<details>
<summary><strong>Without flakes</strong></summary>

```nix
let
  nixium = import (fetchTarball "https://github.com/wspyams/nixium/archive/main.tar.gz");
in
{
  imports = [
    nixium.nixosModules.default
    ./browser.nix
  ];
}
```

</details>

Fully quit the browser and start it again to load your settings.

### Binary cache

Helium, Zen, Waterfox and Floorp for `x86_64-linux` are in a binary cache:

```nix
{
  nix.settings = {
    extra-substituters = [ "https://nixium.cachix.org" ];
    extra-trusted-public-keys = [
      "nixium.cachix.org-1:4oUyDNpsp/YOKD5qrHs+UuNLRyhgeL4rebshFmhZVlE="
    ];
  };
}
```

Switch to this configuration once before you add a browser, because Nix only uses the cache afterwards. With Home Manager alone, you also have to be in `trusted-users`. The cache only has builds with nixium's own nixpkgs, so `inputs.nixium.inputs.nixpkgs.follows` can miss it.

## License

[MIT](LICENSE), with parts of others in [NOTICE](NOTICE). Not affiliated with any browsers supported.
