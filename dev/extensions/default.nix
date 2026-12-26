{
  definitions ? [ ],
  pkgs,
  sources,
}:
let
  inherit (pkgs) lib;

  evaluate =
    extensions:
    lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [
        (import ../../modules/common sources)
        {
          programs.nixium = {
            extensionDefinitions = definitions;
            firefox = { inherit extensions; };
          };
        }
      ];
    };
  inherit ((evaluate { })._module.args) catalog;

  options = option: option.type.getSubOptions [ ];
  extensions = (options (evaluate { }).options.programs.nixium.firefox).extensions;
  hasSettings =
    name: known: known.ids.firefox != null && options (options extensions).${name} ? settings;

  another =
    values: path: spec:
    let
      name = lib.concatStringsSep "." path;
    in
    if values ? ${name} then
      values.${name}
    else if spec ? options then
      lib.mapAttrs (part: another values (path ++ [ part ])) spec.options
    else if spec ? values then
      let
        others = lib.filter (value: value != spec.default or null) (map (choice: choice.value) spec.values);
      in
      if spec.type == "strings" then others else lib.head others
    else if spec.type == "boolean" then
      !(spec.default or false)
    else if lib.isInt spec.default or null || lib.isFloat spec.default or null then
      spec.default + 1
    else if spec.type == "strings" then
      spec.default or [ ] ++ [ "example.org" ]
    else if spec.type == "object" then
      { "example.org" = true; }
    else if spec.type == "string" && lib.hasPrefix "#" spec.default or "" then
      "#123456"
    else
      throw "`dev/extensions/settings.nix` needs a value for `${name}`";
  # These can keep others from being read, so they get a start of their own
  isSwitch =
    name: lib.match "(.*[^a-z])?(enabled?|disabled?|sync|paused)([^a-z].*)?" (lib.toLower name) != null;
  special = import ./settings.nix;

  test =
    name: known:
    let
      data = lib.importJSON known.data;
      own = special.${name} or { };
      settings = lib.mapAttrs (setting: another (own.values or { }) [ setting ]) data.settings;
      switches = lib.filterAttrs (setting: _: isSwitch setting) settings;
      starts = lib.filter (settings: settings != { }) [
        (removeAttrs settings (lib.attrNames switches))
        switches
      ];
      xpi = pkgs.fetchurl { inherit (data.package) url sha256; };
      browser =
        settings:
        (evaluate {
          ${name} = {
            enable = true;
            inherit settings xpi;
          };
        }).config.programs.nixium.firefox;
      case = pkgs.writers.writeJSON "${name}.json" {
        id = known.ids.firefox;
        plain = lib.getExe (browser { }).finalPackage;
        starts = map (
          settings:
          let
            declared = browser settings;
          in
          {
            program = lib.getExe declared.finalPackage;
            inherit settings;
            declared =
              if known.website == null then
                lib.filterAttrs (_: value: value != null) (declared.extensions.${known.ids.firefox}.storage or { })
              else
                { inherit (declared.websites.${known.website}) localStorage; };
          }
        ) starts;
        inherit xpi;
        inherit (known) path storage website;
        names = lib.attrNames data.settings;
        indirect =
          if own.indirect or [ ] == "all" then lib.attrNames data.settings else own.indirect or [ ];
        errors = own.errors or [ ];
        hidden = own.hidden or false;
      };
    in
    pkgs.runCommand "extension-${name}"
      {
        nativeBuildInputs = [
          pkgs.openssl
          pkgs.python3
        ];
        env.FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ ]; };
      }
      ''
        set -o pipefail
        export HOME=$PWD
        python ${./test.py} ${case} | tee "$out"
      '';
in
# So that a pull request can build the test of any name
lib.mapAttrs (
  name: known: if hasSettings name known then test name known else pkgs.emptyFile
) catalog
