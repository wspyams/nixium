{
  inputs,
  lib,
  nixium,
  pkgs,
  withoutFlakes,
}@arguments:
let
  inherit (inputs) home-manager hjem;

  nixos =
    modules:
    (lib.nixosSystem {
      modules = modules ++ [
        {
          nixpkgs.pkgs = pkgs;
          system.stateVersion = lib.trivial.release;
          users.users.alice.isNormalUser = true;
        }
      ];
    }).config;
  home = {
    home.stateVersion = lib.trivial.release;
  };
  chromium = lib.filterAttrs (_: browser: browser.engine == "chromium") (
    import ../../browsers { inherit lib; }
  );
  # Whether a browser takes these settings. Without a system around it, which takes longer
  accepts = acceptsWith {
    inherit pkgs;
    source = ../..;
  };
  acceptsWith =
    { pkgs, source }:
    id: settings:
    let
      browser =
        (lib.evalModules {
          specialArgs = { inherit pkgs; };
          modules = [
            (import (source + "/modules/common") withoutFlakes.sources)
            { programs.nixium.${id} = settings; }
          ];
        }).config.programs.nixium.${id};
    in
    (builtins.tryEval (lib.deepSeq browser.allPolicies browser.finalPackage.drvPath)).success;
  fails = id: settings: !accepts id settings;
  # Without what is in the store of Zen
  acceptsWithoutStore = acceptsWith {
    inherit pkgs;
    source = builtins.path {
      name = "without-mods";
      path = ../..;
      filter = path: _: baseNameOf path != "mods.json";
    };
  };
  acceptsWithoutUnfree = acceptsWith {
    pkgs = import inputs.nixpkgs { inherit (pkgs.stdenv.hostPlatform) system; };
    source = ../..;
  };
  # With an ID that exists, so that nothing else is wrong
  chromiumStorage = local: {
    extensions.oboonakemofpalcgghocfoadofidjkkk.storage = { inherit local; };
  };
  firefoxStorage = local: {
    extensions."keepassxc-browser@keepassxc.org".storage = { inherit local; };
  };
  websiteCookie = cookie: { websites."https://example.org".cookies.token = cookie; };
  container = {
    icon = "cart";
    color = "red";
  };
  policies = config: config.environment.etc."brave/policies/managed/nixium-brave.json".source;

  enforced =
    config:
    (import ../../modules/lib.nix { inherit lib; }).machine config (browser: browser.allPolicies);

  recommended = config: config.environment.etc."brave/policies/recommended/nixium-brave.json".source;

  system = nixos [
    nixium.nixosModules.default
    ./example.nix
  ];
  systemWithoutFlakes = nixos [
    withoutFlakes.nixosModules.default
    ./example.nix
  ];
  unsafe = nixos [
    nixium.unsafe.nixosModules.default
    ./example.nix
    {
      programs.nixium.brave = {
        extensions.oboonakemofpalcgghocfoadofidjkkk.storage.indexedDB.a.b.c = 1;
        websites = lib.genAttrs (origins ++ wrongOrigins) (_: { });
        profileSettings."Profile 1".websites."http://localhost:8000" = {
          cookies.token.value._secret = "/run/token";
          indexedDB.a.b.c = 1;
        };
      };
    }
  ];
  origins = [
    "https://www.example.org"
    "http://localhost:8000"
    "https://[::1]:8443"
    "http://192.168.1.1"
  ];
  wrongOrigins = [
    "example.org"
    "https://example.org/"
    "https://*.example.org"
    "https://Example.org"
    "https://example.org:443"
    "http://example.org:80"
    "https://example.org:99999"
    "https://example..org"
    "https://127.1"
    "https://[0:0::1]"
  ];
  isAccepted = name: (builtins.tryEval unsafe.programs.nixium.brave.websites.${name}.origin).success;
  withHomeManager = nixos [
    home-manager.nixosModules.default
    nixium.nixosModules.default
    {
      home-manager.users.alice.imports = [
        nixium.homeModules.default
        ./example.nix
        home
      ];
    }
  ];
  withHjem = nixos [
    hjem.nixosModules.default
    nixium.nixosModules.default
    {
      hjem.extraModules = [ nixium.hjemModules.default ];
      hjem.users.alice.imports = [ ./example.nix ];
    }
  ];
  hjemAlone = nixos [
    hjem.nixosModules.default
    {
      hjem.extraModules = [ nixium.hjemModules.default ];
      hjem.users.alice.imports = [ ./example.nix ];
    }
  ];
  systemAndUser = nixos [
    home-manager.nixosModules.default
    nixium.nixosModules.default
    {
      programs.nixium.brave = {
        enable = true;
        bookmarks = [
          {
            name = "System";
            url = "https://example.org";
          }
        ];
        search = {
          default = "system";
          engines = lib.genAttrs [ "system" "other" ] (_: {
            url = "https://example.org/?q={searchTerms}";
            suggestUrl = "https://example.org/suggest";
          });
        };
      };
      home-manager.users.alice.imports = [
        nixium.homeModules.default
        ./example.nix
        home
      ];
    }
  ];
  twoDefaults = nixos [
    home-manager.nixosModules.default
    nixium.nixosModules.default
    {
      programs.nixium.brave = {
        enable = true;
        policies = {
          DefaultSearchProviderSearchURL = "https://system.example.org/?q={searchTerms}";
          DefaultSearchProviderSuggestURL = "https://system.example.org/suggest";
        };
      };
      home-manager.users.alice = {
        imports = [
          nixium.homeModules.default
          home
        ];
        programs.nixium.brave = {
          enable = true;
          policies.DefaultSearchProviderSearchURL = "https://user.example.org/?q={searchTerms}";
        };
      };
    }
  ];
  withFirefoxOfNixos = nixos [
    nixium.nixosModules.default
    {
      programs.firefox.enable = true;
      programs.nixium.firefox = {
        enable = true;
        policies.DisableTelemetry = true;
      };
    }
  ];
  homeManagerAlone =
    (home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        nixium.homeModules.default
        ./example.nix
        home
        {
          home = {
            username = "alice";
            homeDirectory = "/home/alice";
          };
        }
      ];
    }).config;
in
{
  launcher = pkgs.callPackage ./launcher.nix { inherit (withoutFlakes) sources; };
  presets = pkgs.callPackage ./presets.nix { inherit (withoutFlakes) sources; };
  extension = pkgs.callPackage ./extension.nix { inherit (withoutFlakes) sources; };
  external = pkgs.callPackage ./external.nix { inherit (withoutFlakes) sources; };
  cookies = pkgs.callPackage ./cookies.nix { };
  storage = pkgs.callPackage ./storage.nix { };
  indexeddb = pkgs.callPackage ./indexeddb.nix { };
  localstorage = pkgs.callPackage ./localstorage.nix { };
  extensions = pkgs.callPackage ./extensions.nix { inherit (withoutFlakes) sources; };
  firefox = pkgs.callPackage ./firefox.nix { inherit (withoutFlakes) sources; };
  zen =
    let
      typescript = "${pkgs.callPackage ../typescript { }}/dev/typescript";
    in
    pkgs.runCommand "nixium-zen" { } ''
      HOME=$PWD ${typescript}/node_modules/.bin/vitest run --root ${typescript} zen
      touch "$out"
    '';

  modules =
    assert policies system == policies systemWithoutFlakes;
    assert policies system == policies unsafe;
    assert !(system.programs.nixium.brave ? websites);
    assert lib.filter isAccepted (origins ++ wrongOrigins) == origins;
    assert policies system == policies withHomeManager;
    assert policies system == policies withHjem;
    assert recommended system == recommended withHomeManager;
    assert recommended system == recommended withHjem;

    assert
      system.programs.nixium.microsoft-edge.allPolicies.ManagedFavorites
      == system.programs.nixium.microsoft-edge.bookmarks;
    assert
      map (bookmark: bookmark.name) (enforced systemAndUser).brave.ManagedBookmarks == [
        "System"
        "Nix"
      ];
    assert
      map (engine: engine.shortcut) (enforced systemAndUser).brave.SiteSearchSettings == [
        "other"
        "wiki"
      ];
    # The whole engine of the user
    assert !((enforced twoDefaults).brave ? DefaultSearchProviderSuggestURL);
    assert recommended systemAndUser == recommended system;
    # Only where the machine sets the policy
    assert systemAndUser.programs.nixium.brave.resetsSearch;
    assert !homeManagerAlone.programs.nixium.brave.resetsSearch;
    assert !(system.programs.nixium.vivaldi ? search);
    # These would replace the extensions of Chromium and Helium, which read the same directory
    assert !(system.programs.nixium.ungoogled-chromium.allPolicies ? ExtensionSettings);
    assert lib.any (lib.hasInfix "DefaultSearchProviderSearchURL") homeManagerAlone.warnings;
    assert accepts "brave" (chromiumStorage {
      token._secret = "/run/token";
    });
    assert accepts "firefox" (firefoxStorage {
      token._secret = "/run/token";
    });
    assert fails "brave" { search.default = "missing"; };
    assert fails "brave" (chromiumStorage {
      token._secret = ./example.nix;
    });
    assert fails "brave" (chromiumStorage {
      list = [ { _secret = "/run/token"; } ];
    });
    assert fails "firefox" (firefoxStorage {
      token._secret = "${./example.nix}";
    });
    assert fails "brave" (chromiumStorage {
      token._secret = "/run/..${./example.nix}";
    });
    assert fails "firefox" { websites."https://example.org".localStorage.a.b._secret = "/run/token"; };
    assert accepts "firefox" (websiteCookie {
      value = "a b";
    });
    assert fails "firefox" (websiteCookie {
      value = "a;b";
    });
    assert fails "firefox" (websiteCookie {
      value._secret = "${./example.nix}";
    });
    assert fails "firefox" (websiteCookie {
      value = "a";
      domain = "ample.org";
    });
    assert fails "firefox" (websiteCookie {
      value = "a";
      secure = false;
      sameSite = "none";
    });
    assert fails "firefox" { websites."https://example.org".cookies."a=b".value = "c"; };
    assert fails "firefox-esr" {
      containers.work = {
        icon = "robot";
        color = "red";
      };
    };
    assert fails "helium" {
      containers.work = {
        icon = "cart";
        color = "red";
      };
      preferences."helium.containers.list" = [ ];
    };
    assert fails "firefox" { css.interface = true; };
    assert fails "firefox" { workspaces.work = { }; };
    assert accepts "zen" {
      containers = { inherit container; };
      profileSettings.work.workspaces.work.container = "container";
    };
    assert fails "zen" { workspaces.work.container = "missing"; };
    assert accepts "zen" {
      mods.remove-tab-x = {
        enable = true;
        preferences."mod.remove-tab-x.scope" = "pinned";
      };
      profileSettings.work.mods.remove-tab-x.enable = false;
    };
    assert fails "zen" { mods.remove-tab-y.enable = true; };
    assert fails "zen" { mods.remove-tab-x.preferences.missing = true; };
    assert fails "zen" { mods.remove-tab-x.preferences."mod.remove-tab-x.scope" = "missing"; };
    assert acceptsWithoutStore "zen" { workspaces.work = { }; };
    assert acceptsWithoutUnfree "zen" { mods.own.src = ../..; };
    assert !acceptsWithoutUnfree "zen" { mods.remove-tab-x.enable = true; };
    assert fails "zen" { keyboardShortcuts.missing.key = "a"; };
    assert fails "zen" { keyboardShortcuts.key_find.key = "F2"; };
    assert accepts "zen" { keyboardShortcuts.key_find.key = "ü"; };
    assert fails "firefox" { search.engines.nix.url = "https://example.org"; };
    assert fails "firefox" { bookmarks = [ { name = "Nix"; } ]; };

    assert withHomeManager.home-manager.users.alice.warnings == [ ];
    assert lib.length homeManagerAlone.warnings == lib.length (lib.attrNames chromium);
    # The policies of Firefox do nothing next to the file that this option writes
    assert lib.length withFirefoxOfNixos.warnings == 1;
    assert lib.length hjemAlone.hjem.users.alice.warnings == lib.length homeManagerAlone.warnings;
    pkgs.linkFarm "nixium-modules" {
      etc = system.system.build.etc;
      home-manager = homeManagerAlone.home-files;
      home-manager-packages = withHomeManager.home-manager.users.alice.home.path;
      hjem = pkgs.writeText "hjem-files.json" (
        builtins.toJSON (lib.mapAttrs (_: f: f.source) hjemAlone.hjem.users.alice.xdg.config.files)
      );
    };
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isx86_64 {
  formatting =
    let
      isFormatted =
        file:
        lib.any file.hasExt [
          "nix"
          "rs"
          "sh"
          "yml"
        ];
      source = lib.fileset.toSource {
        root = ../..;
        fileset = lib.fileset.fileFilter isFormatted ../..;
      };
    in
    pkgs.runCommand "nixium-formatting"
      { nativeBuildInputs = [ nixium.formatter.${pkgs.stdenv.hostPlatform.system} ]; }
      ''
        cp -r --no-preserve=mode ${source} source
        cd source
        treefmt --ci
        touch "$out"
      '';
}
