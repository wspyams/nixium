{ pkgs, sources }:
let
  inherit (pkgs) lib;
  key = "bml4aXVt";
  id = lib.stringAsChars (
    digit: lib.elemAt (lib.stringToCharacters "abcdefghijklmnop") (lib.fromHexString digit)
  ) (lib.substring 0 32 (builtins.hashString "sha256" "nixium"));
  extension = pkgs.linkFarm "extension" {
    "storage.js" = pkgs.runCommandLocal "storage.js" { nativeBuildInputs = [ pkgs.esbuild ]; } ''
      esbuild ${./extension.ts} --bundle --outfile="$out"
    '';
    "manifest.json" = pkgs.writeText "manifest.json" (
      builtins.toJSON {
        manifest_version = 3;
        name = "nixium";
        version = "1";
        inherit key;
        background.service_worker = "storage.js";
        permissions = [
          "storage"
          "unlimitedStorage"
        ];
      }
    );
  };

  text = "日本";
  list = [
    true
    null
    1.5
  ];
  values = {
    options.declared = 2;
    new = { inherit text list; };
  };
  record = {
    inherit text;
    list = list ++ [ (-7) ];
    long = lib.strings.replicate 100000 "x";
  };
  declared = {
    storage = {
      local = values;
      sync = values;
      indexedDB.test = {
        counted."-1" = record;
        named.new = record;
      };
    };
    localStorage = {
      theme = text;
      options = {
        declared = 2;
        inherit list;
      };
    };
    cookies = {
      login = {
        value._secret = "/build/token";
        httpOnly = true;
      };
      theme.value = "dark";
      taken.value = "from here";
    };
    indexedDB.site.settings.theme = {
      inherit text list;
    };
  };
  removed.storage = lib.mapAttrs (_: _: { }) declared.storage;
  # For a profile that the browser has not made yet
  first.localStorage = {
    theme = "first";
    options.declared = 1;
  };

  # The user has a container with the name of the first
  containersWith =
    name:
    lib.mapAttrs
      (_: name: {
        inherit name;
        icon = "briefcase";
        color = "orange";
      })
      {
        work = name;
        vault = "Vault";
        twin = "Vault";
      };
  firefoxSteps = {
    first = first // {
      cookies = declared.cookies // {
        theme.value = "light";
      };
      containers = containersWith "Work";
      css = {
        interface = "#nav-bar { outline: 7px solid !important; }";
        websites = "body { color: red; }";
      };
    };
    declared = declared // {
      indexedDB = declared.indexedDB // {
        missing.settings.theme = 1;
      };
      containers = containersWith "Job";
      css.interface = "#nav-bar { outline: 8px solid !important; }";
      storage = {
        inherit (declared.storage) sync;
        local = values // {
          token._secret = "/build/token";
          pipe._secret = "/build/pipe";
        };
      };
    };
    removed = { };
  };

  mod =
    style:
    pkgs.linkFarm "mod" {
      "chrome.css" = pkgs.writeText "chrome.css" "#nav-bar { outline: ${style} !important; }";
      "preferences.json" = pkgs.writeText "preferences.json" (
        builtins.toJSON [
          {
            property = "test.width";
            label = "Width";
            type = "string";
            defaultValue = "6px";
          }
        ]
      );
    };
  zenSteps = [
    {
      containers = containersWith "Work";
      workspaces = {
        work = {
          name = "Work";
          icon = "💼";
          container = "work";
          theme.colors = [ "#ff8000" ];
          position = 1;
        };
        mail.position = -1;
        tabs = { };
        closed = { };
      };
      mods = {
        test = {
          src = mod "var(--test-width) solid";
          preferences."test.width" = "7px";
        };
        # From the store: without preferences, with some that have their default, and with one that is set
        bleeding-corners-fix.enable = true;
        customize-font-size.enable = true;
        custom-uifont = {
          enable = true;
          preferences = {
            "theme.custom_uifont.default" = "Custom";
            "theme.custom_uifont.custom" = "made-up";
          };
        };
      };
      keyboardShortcuts = {
        zen-compact-mode-toggle = {
          key = "y";
          modifiers = [
            "ctrl"
            "alt"
          ];
        };
        zen-copy-url.key = null;
      };
    }
    {
      workspaces = {
        work.name = "Job";
        mine = {
          name = "Mine";
          icon = "🏠";
        };
      };
      mods = {
        test.src = mod "var(--test-width) solid"; # with the default of its preference
        bleeding-corners-fix.enable = false;
      };
      keyboardShortcuts.zen-compact-mode-toggle.key = "VK_F8";
    }
    {
      workspaces = { };
      mods = { };
      keyboardShortcuts = { };
    }
  ];

  # The features of Floorp. Each step has a panel with its name in the sidebar
  floorpSteps =
    lib.mapAttrs
      (
        name: settings:
        lib.recursiveUpdate {
          panelSidebar.data = [
            {
              id = name;
              type = "web";
              url = "http://localhost:8000";
              width = 0;
            }
          ];
        } settings
      )
      {
        first = {
          keyboardShortcuts.shortcuts.reload = {
            action = "gecko-reload";
            key = "F9";
          };
          mouseGestures.trailWidth = 7;
          pwa.enabled = false;
          tabUnloading.minInactiveMinutes = 20;
          workspaces.spaces.vault = {
            name = "Vault";
            icon = "key";
            container = "vault";
          };
        };
        declared = {
          mouseGestures = {
            enabled = true;
            trailWidth = 8;
          };
          workspaces.spaces.vault.name = "Safe";
        };
      };

  byEngine = lib.groupBy (name: browsers.${name}.engine) (lib.attrNames browsers);
  browsers = import ../../browsers { inherit lib; };

  evaluate =
    name: id:
    {
      storage ? { },
      localStorage ? { },
      cookies ? { },
      indexedDB ? { },
      ...
    }@settings:
    (lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [
        (import ../../modules/common sources)
        ../../modules/chromium/unsafe.nix
        {
          programs.nixium.${name} = {
            httpsOnly = false; # LibreWolf turns it on
            cookies = {
              default = "block";
              allow = [
                "http://127.0.0.1:8000"
                "http://example.org:8000"
                "http://localhost:8000"
              ];
              block = [ "http://b.example.org:8000" ];
              sessionOnly = [ "http://s.example.org:8000" ];
            };
            extensions = lib.optionalAttrs (storage != { }) { ${id} = { inherit storage; }; };
            websites."http://localhost:8000" = {
              inherit indexedDB localStorage;
              # Not possible with Edge
              cookies = lib.optionalAttrs (name != "microsoft-edge") cookies;
            };
          }
          // removeAttrs settings [
            "storage"
            "localStorage"
            "cookies"
            "indexedDB"
          ];
        }
      ];
    }).config.programs.nixium.${name};

  # Firefox does not follow the links of a farm
  firefoxExtension = pkgs.runCommand "extension" { } "cp -rL ${firefoxFiles} $out";
  firefoxFiles = pkgs.linkFarm "extension" {
    "storage.js" = pkgs.writeText "storage.js" ''
      Promise.all([browser.storage.local.get(), browser.storage.sync.get()]).then(([local, sync]) =>
        fetch("http://localhost:8000", { method: "POST", body: JSON.stringify({ local, sync }) }),
      );
    '';
    "manifest.json" = pkgs.writeText "manifest.json" (
      builtins.toJSON {
        manifest_version = 2;
        name = "nixium";
        version = "1";
        browser_specific_settings.gecko.id = "nixium@example.org";
        background.scripts = [ "storage.js" ];
        permissions = [
          "storage"
          "http://localhost/*"
        ];
      }
    );
  };
in
lib.genAttrs byEngine.firefox (
  name:
  let
    programOf = settings: lib.getExe (evaluate name "nixium@example.org" settings).finalPackage;
    stepOf =
      step:
      programOf (firefoxSteps.${step} // lib.optionalAttrs (name == "floorp") floorpSteps.${step} or { });
  in
  pkgs.runCommand "storage-in-${name}"
    {
      nativeBuildInputs = [ pkgs.python3 ];
      env.FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ ]; };
    }
    ''
      export HOME=$PWD
      echo made-up > token
      mkfifo pipe
      export PYTHONPATH=${
        lib.fileset.toSource {
          root = ./.;
          fileset = ./marionette.py;
        }
      }
      { python ${./firefox.py} ${firefoxExtension} \
        ${stepOf "first"} ${stepOf "declared"} ${stepOf "removed"} \
        ${lib.optionalString (name == "floorp") "floorp"} \
        ${lib.optionalString (name == "zen") "&& python ${./zen.py} ${toString (map programOf zenSteps)}"}
      } || { grep -v -e RSLoader -e Remote browser.log | tail -n 20; exit 1; }
      touch "$out"
    ''
)
// lib.genAttrs byEngine.chromium (
  name:
  let
    browser = browsers.${name};
    applyOf = settings: lib.getExe (evaluate name id settings).apply;
    inherit (evaluate name id { }) allPolicies package;
    policies = pkgs.writeText "policies.json" (builtins.toJSON allPolicies);
    # Brave Origin only shows its own page until it is paid for
    hasContainers = name != "brave-origin" && evaluate name id { } ? containers;
  in
  pkgs.runCommand "storage-in-${name}"
    {
      nativeBuildInputs = [
        pkgs.python3
        pkgs.util-linux
      ];
      env.FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ ]; };
    }
    ''
      export HOME=$PWD/home
      export XDG_CONFIG_HOME=$PWD/nixium
      directory=$XDG_CONFIG_HOME/${browser.linuxDir}
      mkdir -p "$HOME" "$directory"
      echo made-up > token
      # The browser only reads policies there
      cat > with-policies <<'EOF'
      set -e
      cp -r /etc etc
      mount -t tmpfs etc /etc
      cp -r etc/. /etc
      install -D ${policies} /etc/${browser.policyDir}/managed/policies.json
      exec "$@"
      EOF
      unshare --user --map-root-user --mount sh with-policies python ${./chromium.py} ${name} ${
        lib.getExe' package (package.meta.mainProgram or name)
      } \
        "$directory" ${extension} ${id} \
        ${
          applyOf (first // lib.optionalAttrs (name == "ungoogled-chromium") { webStore.enable = true; })
        } ${applyOf declared} ${applyOf removed} \
        ${
          lib.optionalString hasContainers (applyOf {
            containers = containersWith "Job";
          })
        } \
        || { grep -v dbus browser.log | tail -n 20; exit 1; }
      touch "$out"
    ''
)
