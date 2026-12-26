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
    bookmark_bar.visibility_state = 0;
    helium.browser.layout = 0;
    other = "kept";
  };
in
testers.testEqualContents {
  assertion = "The launcher changes only declared preferences";
  expected = json.generate "expected.json" [
    {
      bookmark_bar = {
        show_on_all_tabs = false;
        visibility_state = 1;
      };
      helium.browser.layout = 1;
      other = "kept";
    }
    {
      bookmark_bar = { };
      helium.browser = { };
      other = "kept";
    }
  ];
  actual =
    runCommand "actual.json"
      {
        nativeBuildInputs = [ jq ];
        env.XDG_CONFIG_HOME = ".";
      }
      ''
        install -D --mode=600 ${before} net.imput.helium/Default/Preferences
        install -D --mode=600 ${before} "net.imput.helium/Profile 1/Preferences"
        ${launch {
          layout = "vertical";
          bookmarksBar.show = true;
          preferences.homepage = "https://example.org/";
          profileSettings."Profile 1".layout = "dynamic";
        }}
        ${launch {
          layout = "vertical";
          bookmarksBar.show = false;
          profileSettings.Default.layout = "compact";
        }}
        jq --slurp --sort-keys . net.imput.helium/*/Preferences > "$out"
      '';
}
