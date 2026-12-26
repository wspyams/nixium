{ pkgs, sources }:
let
  inherit (pkgs) lib;
  key = "bml4aXVt";
  id = lib.stringAsChars (
    digit: lib.elemAt (lib.stringToCharacters "abcdefghijklmnop") (lib.fromHexString digit)
  ) (lib.substring 0 32 (builtins.hashString "sha256" "nixium"));
  extension = pkgs.linkFarm "extension" {
    "storage.js" = pkgs.runCommandLocal "storage.js" { nativeBuildInputs = [ pkgs.esbuild ]; } ''
      esbuild ${./storage.ts} --bundle --outfile="$out"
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
      containers = containersWith "Work";
      css = {
        interface = "#nav-bar { outline: 7px solid !important; }";
        websites = "body { color: red; }";
      };
    };
    declared = declared // {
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

  byEngine = lib.groupBy (name: browsers.${name}.engine) (lib.attrNames browsers);
  browsers = import ../../browsers { inherit lib; };

  evaluate =
    name: id:
    {
      storage ? { },
      localStorage ? { },
      ...
    }@settings:
    (lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [
        (import ../../modules/common sources)
        ../../modules/chromium/unsafe.nix
        {
          programs.nixium.${name} = {
            extensions = lib.optionalAttrs (storage != { }) { ${id} = { inherit storage; }; };
            websites."http://localhost:8000" = { inherit localStorage; };
          }
          // removeAttrs settings [
            "storage"
            "localStorage"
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
      python ${./firefox.py} ${firefoxExtension} \
        ${programOf firefoxSteps.first} ${programOf firefoxSteps.declared} ${programOf firefoxSteps.removed} \
        || { grep -v -e RSLoader -e Remote browser.log | tail -n 20; exit 1; }
      touch "$out"
    ''
)
// lib.genAttrs byEngine.chromium (
  name:
  let
    browser = browsers.${name};
    applyOf = settings: lib.getExe (evaluate name id settings).apply;
    inherit (evaluate name id { }) package;
    # Brave Origin only shows its own page until it is paid for
    hasContainers = name != "brave-origin" && evaluate name id { } ? containers;
  in
  pkgs.runCommand "storage-in-${name}"
    {
      nativeBuildInputs = [ pkgs.python3 ];
      env.FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ ]; };
    }
    ''
      export HOME=$PWD/home
      export XDG_CONFIG_HOME=$PWD/nixium
      directory=$XDG_CONFIG_HOME/${browser.linuxDir}
      mkdir -p "$HOME" "$directory"
      python ${./test.py} ${name} ${lib.getExe' package (package.meta.mainProgram or name)} \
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
