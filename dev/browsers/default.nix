# What nixium writes into the storage of extensions, read by each browser itself
{ pkgs, sources }:
let
  inherit (pkgs) lib;
  key = "bml4aXVt";
  id = lib.stringAsChars (
    digit: lib.elemAt (lib.stringToCharacters "abcdefghijklmnop") (lib.fromHexString digit)
  ) (lib.substring 0 32 (builtins.hashString "sha256" "nixium"));
  extension = pkgs.linkFarm "extension" {
    "storage.js" = ./storage.js;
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
    local = values;
    sync = values;
    indexedDB.test = {
      counted."-1" = record;
      named.new = record;
    };
  };
  removed = lib.mapAttrs (_: _: { }) declared;

  chromium = lib.filterAttrs (_: browser: browser.engine == "chromium") (
    import ../../browsers { inherit lib; }
  );
in
lib.mapAttrs (
  name: browser:
  let
    evaluate =
      storage:
      (lib.evalModules {
        specialArgs = { inherit pkgs; };
        modules = [
          (import ../../modules/common sources)
          ../../modules/chromium/unsafe.nix
          { programs.nixium.${name}.extensions.${id} = { inherit storage; }; }
        ];
      }).config.programs.nixium.${name};
    inherit (evaluate { }) package;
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
        ${lib.getExe (evaluate declared).apply} ${lib.getExe (evaluate removed).apply} \
        || { grep -v dbus browser.log | tail -n 20; exit 1; }
      touch "$out"
    ''
) chromium
