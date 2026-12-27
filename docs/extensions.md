# Extensions

- [Settings](#settings)
- [User scripts](#user-scripts)
- [User styles (alpha)](#user-styles-alpha)
- [Secrets](#secrets)
- [A fixed version](#a-fixed-version)
- [Options for another extension](#options-for-another-extension)
- [IndexedDB (alpha)](#indexeddb-alpha)

> [!WARNING]
> In browsers based on Chromium, removing an extension's entry deletes the extension with its data. In those based on Firefox it stays installed, `mode = "blocked"` uninstalls it.

## Settings

```nix
{
  programs.nixium.helium = {
    enable = true;
    extensions = {
      dark-reader = {
        enable = true;
        settings.theme.brightness = 80;
      };
      jldhpllghnbhlbpcmnajkpdmadaolakh = { }; # Todoist, by its ID
    };
  };
}
```

- [These extensions](../data/extensions.json) have a name, and [these](../extensions) also `settings`. The list goes by popularity and is no recommendation. In browsers based on Chromium, the settings of BetterTTV and FrankerFaceZ need the [unsafe modules](#indexeddb-alpha).
- Any other is installed by its ID. Firefox has other IDs, such as `"support@todoist.com"`.
- What has no `settings` can have `storage.sync` and `storage.local`. To see the names and values, open the extension's options, press F12 and run `await chrome.storage.sync.get()` in the console, or the same with `local`.

The data from before the first change stays in `nixium-backup`, in the directory of the browser. For Firefox, it is in the profile and has each changed value. To restore those, remove the declaration and pass what the file contains to `chrome.storage.local.set()` in that console, or to the same with `sync`.

## User scripts

```nix
{
  programs.nixium.helium = {
    enable = true;
    extensions.violentmonkey = {
      enable = true;
      scripts.example.source = ./example.user.js;
      # Each `@require` of the scripts
      libraries."https://code.jquery.com/jquery-3.7.1.min.js" = ./jquery.js;
    };
  };
}
```

A script is stored under a number made from its name, so with another name it loses the values that it had stored. Set `id` to keep the number.

## User styles (alpha)

```nix
{
  programs.nixium.helium = {
    enable = true;
    extensions.stylus = {
      enable = true;
      styles = {
        github = {
          source = ./github.user.less;
          variables.accentColor = "mauve";
        };
        "No underlines".sections = [
          {
            code = "a { text-decoration: none; }";
            domains = [ "example.org" ];
          }
        ];
      };
    };
  };
}
```

This needs the [unsafe modules](#indexeddb-alpha). A style with `source` only shows once Stylus has downloaded and compiled it, at its next search for updates.

## Secrets

Every user of the machine can read what you set. For a password or token in `storage`, give the path of a file instead, for example from agenix:

```nix
{ config, ... }:
{
  age.secrets.kagi = {
    file = ./kagi.age;
    owner = "sam";
  };
  programs.nixium.helium = {
    enable = true;
    extensions.cdglnehniifkbagbbombnjghhcihifij.storage.local = { # Kagi Search
      session_token._secret = config.age.secrets.kagi.path;
      sync_existing = false;
    };
  };
}
```

It is read when the browser starts. The extension then keeps the value in your profile, where the programs that you run can read it.

## A fixed version

```nix
{
  programs.nixium.helium = {
    enable = true;
    extensions.keepassxc-browser = {
      enable = true;
      crx = ./keepassxc-browser.crx;
    };
  };
}
```

For Firefox, use `xpi`. An older version does not replace a newer one that is installed.

## Options for another extension

```sh
nix run github:wspyams/nixium#extension -- librezam
```

This looks up an extension by its name at addons.mozilla.org, or by its GitHub repository such as `owner/name`. It writes `librezam.nix`, which you check and complete, and `librezam.json` with the settings. Run it with `librezam.nix` after a change.

```nix
{
  programs.nixium = {
    extensionDefinitions = [ ./librezam.nix ];
    firefox = {
      enable = true;
      extensions.librezam.enable = true;
    };
  };
}
```

[Contribute it](../CONTRIBUTING.md#extensions), so that others get it too.

## IndexedDB (alpha)

```nix
{
  programs.nixium.chromium = {
    enable = true;
    extensions.clngdbkpkpeebahjckkjfobafhncgmne.storage.indexedDB = { # Stylus
      stylish.styles."-1" = {
        name = "No underlines";
        enabled = true;
        sections = [
          {
            code = "a { text-decoration: none; }";
            domains = [ "example.org" ];
          }
        ];
      };
    };
  };
}
```

This writes an internal format of Chromium and can break with an update, so only the unsafe modules have it: import `inputs.nixium.unsafe.nixosModules.default` instead of `inputs.nixium.nixosModules.default`. With Home Manager or hjem, only the module that has this setting needs to be the unsafe one. The extension has to have run once.
