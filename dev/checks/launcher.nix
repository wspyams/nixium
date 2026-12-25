{
  formats,
  jq,
  lib,
  pkgs,
  runCommand,
  sources,
  testers,
  writeShellScriptBin,
}:
let
  json = formats.json { };

  launch =
    settings:
    lib.getExe
      (lib.evalModules {
        specialArgs = { inherit pkgs; };
        modules = [
          (import ../../modules/common sources)
          { programs.nixium.helium = settings; }
          { programs.nixium.helium.package = writeShellScriptBin "helium" ""; }
        ];
      }).config.programs.nixium.helium.finalPackage;

  before = json.generate "before.json" {
    helium.browser.layout = 0;
    other = "kept";
  };
in
testers.testEqualContents {
  assertion = "The launcher changes only declared preferences";
  expected = json.generate "expected.json" {
    helium.browser.layout = 1;
    other = "kept";
  };
  actual =
    runCommand "actual.json"
      {
        nativeBuildInputs = [ jq ];
        env.XDG_CONFIG_HOME = ".";
      }
      ''
        install -D --mode=600 ${before} net.imput.helium/Default/Preferences
        ${launch {
          layout = "vertical";
          preferences.homepage = "https://example.org/";
        }}
        ${launch { layout = "compact"; }}
        jq --sort-keys . net.imput.helium/Default/Preferences > "$out"
      '';
}
