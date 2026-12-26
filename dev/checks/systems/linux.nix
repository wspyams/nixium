{
  checks,
  inputs,
  lib,
  nixium,
  pkgs,
  withoutFlakes,
}:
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
    import ../../../browsers { inherit lib; }
  );
  policies = config: config.environment.etc."brave/policies/managed/nixium-brave.json".source;

  enforced =
    config:
    (import ../../../modules/lib.nix { inherit lib; }).machine config (browser: browser.allPolicies);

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

  compared = checks.compare {
    "managed policies" = {
      expr = map policies [
        systemWithoutFlakes
        unsafe
        withHomeManager
        withHjem
      ];
      expected = lib.replicate 4 (policies system);
    };
    "recommended policies" = {
      expr = map recommended [
        withHomeManager
        withHjem
        systemAndUser
      ];
      expected = lib.replicate 3 (recommended system);
    };

    "bookmarks of the system and a user" = {
      expr = map (bookmark: bookmark.name) (enforced systemAndUser).brave.ManagedBookmarks;
      expected = [
        "System"
        "Nix"
      ];
    };
    "bookmarks of Edge" = {
      expr = system.programs.nixium.microsoft-edge.allPolicies.ManagedFavorites;
      expected = system.programs.nixium.microsoft-edge.bookmarks;
    };
    "search engines of the system and a user" = {
      expr = map (engine: engine.shortcut) (enforced systemAndUser).brave.SiteSearchSettings;
      expected = [
        "other"
        "wiki"
      ];
    };
    "a user replaces the whole search engine" = {
      expr = (enforced twoDefaults).brave ? DefaultSearchProviderSuggestURL;
      expected = false;
    };
    "the chosen search engine is only reset where the machine sets one" = {
      expr = map (config: config.programs.nixium.brave.resetsSearch) [
        systemAndUser
        homeManagerAlone
      ];
      expected = [
        true
        false
      ];
    };

    "origins of websites" = {
      expr = lib.filter isAccepted (origins ++ wrongOrigins);
      expected = origins;
    };
    "options that a browser does not have" = {
      expr = {
        websites = system.programs.nixium.brave ? websites;
        search = system.programs.nixium.vivaldi ? search;
        # It would replace the extensions of Chromium and Helium, which read the same directory
        extensions = system.programs.nixium.ungoogled-chromium.allPolicies ? ExtensionSettings;
      };
      expected = {
        websites = false;
        search = false;
        extensions = false;
      };
    };

    "warnings" = {
      expr = {
        withHomeManager = lib.length withHomeManager.home-manager.users.alice.warnings;
        homeManagerAlone = lib.length homeManagerAlone.warnings;
        hjemAlone = lib.length hjemAlone.hjem.users.alice.warnings;
        # Its policies do nothing next to the file that this option writes
        withFirefoxOfNixos = lib.length withFirefoxOfNixos.warnings;
        namesPolicy = lib.any (lib.hasInfix "DefaultSearchProviderSearchURL") homeManagerAlone.warnings;
      };
      expected = {
        withHomeManager = 0;
        homeManagerAlone = lib.length (lib.attrNames chromium);
        hjemAlone = lib.length (lib.attrNames chromium);
        withFirefoxOfNixos = 1;
        namesPolicy = true;
      };
    };
  };
in
pkgs.linkFarm "nixium-systems" {
  inherit compared;
  etc = system.system.build.etc;
  home-manager = homeManagerAlone.home-files;
  home-manager-packages = withHomeManager.home-manager.users.alice.home.path;
  hjem = pkgs.writeText "hjem-files.json" (
    builtins.toJSON (lib.mapAttrs (_: f: f.source) hjemAlone.hjem.users.alice.xdg.config.files)
  );
}
