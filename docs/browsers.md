# Browsers

- [Helium](#helium), [Brave](#brave), [Google Chrome](#google-chrome), [Chromium](#chromium), [ungoogled-chromium](#ungoogled-chromium), [Vivaldi](#vivaldi), [Microsoft Edge](#microsoft-edge)
- [Firefox](#firefox), [LibreWolf](#librewolf), [Zen](#zen), [Floorp](#floorp), [Waterfox](#waterfox)

Google Chrome, Vivaldi, Edge, Firefox Beta, Firefox Nightly and the mods of Zen are unfree, so they need `nixpkgs.config.allowUnfree`.

## Helium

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

## Brave

```nix
{
  programs.nixium.brave = {
    enable = true;
    web3 = false;
    ai.enable = false;
    telemetry = false;
    newTab.clock = true;
  };
}
```

`brave-origin` has the same options, except `web3` and `ai.enable`: it is built without those features.

## Google Chrome

```nix
{
  nixpkgs.config.allowUnfree = true;

  programs.nixium.google-chrome = {
    enable = true;
    startup = "last-session";
    bookmarksBar.show = true;
  };
}
```

On Linux, there are also `google-chrome-beta` and `google-chrome-dev`, from [browser-previews](https://github.com/nix-community/browser-previews).

## Chromium

```nix
{
  programs.nixium.chromium = {
    enable = true;
    metrics = false;
    downloads.askWhereToSave = true;
  };
}
```

On Linux, Chromium, `ungoogled-chromium` and Helium read the policies of each other, with the bookmarks and search engines.

## ungoogled-chromium

```nix
{
  programs.nixium.ungoogled-chromium = {
    enable = true;
    webStore.enable = true;
    extensions.oboonakemofpalcgghocfoadofidjkkk.crx = ./keepassxc-browser.crx;
  };
}
```

An extension needs a package in `crx`. `webStore.enable` also lets you add and update extensions on the pages of the Chrome Web Store, with a click for each. It then asks Google every hour about those that you have. It installs [Chromium Web Store](https://github.com/NeverDecaf/chromium-web-store) by NeverDecaf, under the [MIT license](https://github.com/NeverDecaf/chromium-web-store/blob/master/LICENSE).

> [!WARNING]
> With Home Manager or hjem alone, start `ungoogled-chromium` once more before you switch to Chromium. An extension that it just installed or updated loses its data otherwise.

## Vivaldi

```nix
{
  nixpkgs.config.allowUnfree = true;

  programs.nixium.vivaldi = {
    enable = true;
    tabs = {
      position = "left";
      stacking = "accordion";
    };
  };
}
```

## Microsoft Edge

```nix
{
  nixpkgs.config.allowUnfree = true;

  programs.nixium.microsoft-edge = {
    enable = true;
    sidebar = false;
    shopping = false;
    newTab.content = false;
  };
}
```

Edge's source is not public, so set its own preferences in `extraPreferences`.

## Firefox

```nix
{
  programs.nixium.firefox = {
    enable = true;
    telemetry = false;
    ai.enable = false;
    startup = "last-session";
    tabs.vertical = true;
    extensions.ublock-origin = {
      enable = true;
      pinned = true;
    };
  };
}
```

Turn off `programs.firefox` of NixOS: its policies replace these. Your own changes of these settings last until the browser starts again.

| Also | |
| --- | --- |
| `firefox-devedition` | |
| `firefox-esr` | Shares its profiles with Firefox, and does not start with one that a newer Firefox has used. |
| `firefox-beta`, `firefox-nightly` | Only on Linux, with profiles of their own in `~/.config/mozilla`. From [flake-firefox-nightly](https://github.com/nix-community/flake-firefox-nightly). |
| Another one | Set `programs.nixium.firefox.package`, if the package comes from `wrapFirefox` of nixpkgs. |

The browsers below have the options of Firefox too. LibreWolf, Zen and Waterfox have no `telemetry`, because they are built without it.

## LibreWolf

```nix
{
  programs.nixium.librewolf = {
    enable = true;
    bookmarksBar.show = false;
    policies.SanitizeOnShutdown = false;
    extensions.ublock-origin = {
      enable = true;
      xpi = ./ublock-origin.xpi; # stays at this version
      settings.toOverwrite.filterLists = [
        "user-filters"
        "easylist"
      ];
    };
  };
}
```

LibreWolf's own policies stay, except those you set.

## Zen

```nix
{
  programs.nixium.zen = {
    enable = true;
    containers.work = { name = "Work"; icon = "briefcase"; color = "orange"; };
    workspaces = {
      home = { name = "Home"; icon = "🏠"; position = 1; };
      work = {
        name = "Work";
        icon = "💼";
        container = "work";
        theme.colors = [ "#ff8800" "#884400" ];
        position = 2;
      };
    };
    keyboardShortcuts = {
      zen-compact-mode-toggle = { key = "y"; modifiers = [ "ctrl" "alt" ]; };
      zen-copy-url.key = null; # off
    };
  };
}
```

Your own workspaces, tabs and shortcuts stay. You can rename a workspace at any time, because the tabs belong to `home` and `work`. One that you remove here only goes away if it is empty.

There are also `layout`, `compactMode` and `tabs.onRight`. Only on Linux, from [zen-browser-flake](https://github.com/0xc000022070/zen-browser-flake).

### Mods

```nix
{
  nixpkgs.config.allowUnfree = true;

  programs.nixium.zen = {
    enable = true;
    mods = {
      bleeding-corners-fix.enable = true;
      customize-font-size = {
        enable = true;
        preferences."cfs.font.size.tabbar.tabs" = "20px";
      };
      my-mod.src = ./my-mod; # a directory with `chrome.css`
    };
  };
}
```

[These](../data/mods.json) are the mods of [Zen's store](https://zen-browser.app/mods). They are under the license [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/), which does not allow commercial use. A mod changes with nixium, and not by itself. The mods that you install in the browser stay.

## Floorp

```nix
{
  programs.nixium.floorp = {
    enable = true;
    promotions = false;
    design.tabbar.tabbarStyle = "multirow";
    mouseGestures = {
      enabled = true;
      sensitivity = 60;
    };
    keyboardShortcuts.shortcuts.reload = {
      key = "KeyR";
      modifiers.alt = true;
      action = "gecko-reload";
    };
    panelSidebar.data = [ # all of its panels
      { id = "wiki"; type = "web"; url = "https://en.wikipedia.org"; width = 0; }
    ];
    workspaces.spaces.work = { name = "Work"; icon = "briefcase"; };
  };
}
```

There are also `commandPalette`, `contextMenu`, `memory`, `newTab`, `pwa`, `splitView`, `tabUnloading` and `workspaceBackup`. What you do not set stays as it is in the browser. What is replaced for the first time stays in `about:config`, under `nixium.backup`.

Only on Linux, from [Floorp-Nix](https://github.com/Floorp-Projects/Floorp-Nix) of the Floorp project.

## Waterfox

```nix
{
  programs.nixium.waterfox = {
    enable = true;
    promotions = false;
    style = "photon";
    statusBar = true;
    tabs = {
      vertical = true;
      tree = true;
    };
    preferences."browser.tabs.verticalTabs.tree.closeParentBehavior" = "promote-all";
  };
}
```

Only on Linux, where it is the build of the Waterfox project.
