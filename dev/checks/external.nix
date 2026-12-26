{
  jq,
  lib,
  libarchive,
  pkgs,
  runCommand,
  sources,
  testers,
  writeText,
}:
let
  ids = lib.mapAttrs (_: lib.strings.replicate 32) {
    forced = "a";
    other = "b";
    own = "c";
    package = "d";
    without = "e";
  };

  crx = runCommand "extension.crx" { nativeBuildInputs = [ libarchive ]; } ''
    echo '{ "version": "1.2.3" }' > manifest.json
    { printf 'Cr24header'; bsdtar --format=zip -cf - manifest.json; } > "$out"
  '';

  apply =
    extensions:
    lib.getExe
      (lib.evalModules {
        specialArgs = { inherit pkgs; };
        modules = [
          (import ../../modules/common sources)
          { programs.nixium.ungoogled-chromium = { inherit extensions; }; }
        ];
      }).config.programs.nixium.ungoogled-chromium.apply;

  preferences = writeText "preferences.json" (
    builtins.toJSON {
      extensions = {
        pinned_extensions = [ ids.own ];
        settings = lib.mapAttrs' (name: location: lib.nameValuePair ids.${name} { inherit location; }) {
          forced = 7;
          other = 6;
          own = 2;
          package = 6;
          without = 6;
        };
      };
    }
  );
in
testers.testEqualContents {
  assertion = "Extensions stay when ungoogled-chromium takes them over from Chromium";
  # By ID: 1 always stays, 6 only while Chromium declares it
  expected = writeText "expected" ''
    {"${ids.forced}":1,"${ids.other}":6,"${ids.own}":2,"${ids.package}":1,"${ids.without}":1} ["${ids.own}","${ids.package}"]
    ["${ids.own}","${ids.package}"] ["${ids.package}"]
    {"${ids.forced}":1,"${ids.other}":6,"${ids.own}":2,"${ids.package}":1,"${ids.without}":1} ["${ids.own}","${ids.package}"]
    ["${ids.own}","${ids.package}"] ["${ids.package}"]
    {"${ids.forced}":1,"${ids.other}":6,"${ids.own}":2,"${ids.package}":6,"${ids.without}":1} ["${ids.own}","${ids.package}"]
    ["${ids.own}"] []
    user
  '';
  actual =
    runCommand "actual"
      {
        nativeBuildInputs = [ jq ];
        env.XDG_CONFIG_HOME = "config";
      }
      ''
        directory=config/chromium
        external="$directory/External Extensions"
        look() {
          jq -r '.extensions | "\(.settings | map_values(.location)) \(.pinned_extensions)"' \
            "$directory/Profile 1/Preferences" >> "$out"
          echo "$(jq -c keys "$external/external_extensions.json") $(cat "$directory/nixium-extensions.json")" >> "$out"
        }
        install -D --mode=600 ${preferences} "$directory/Profile 1/Preferences"
        install -D --mode=600 ${writeText "damaged" "{"} "$directory/Damaged/Preferences"
        mkdir "$external"
        echo '{ "${ids.own}": { "external_crx": "/own.crx", "external_version": "1" } }' > "$external/external_extensions.json"
        echo user > "$external/${ids.without}.json"

        ${apply {
          ${ids.forced} = { };
          ${ids.package} = {
            inherit crx;
            pinned = true;
          };
          ${ids.without} = { };
        }}
        cmp ${crx} "$(jq -r .${ids.package}.external_crx "$external/external_extensions.json")"
        look
        ${apply { ${ids.package} = { }; }}
        look
        ${apply { }}
        look
        cat "$external/${ids.without}.json" >> "$out"
      '';
}
