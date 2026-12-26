{
  lib,
  libarchive,
  pkgs,
  runCommand,
  sources,
  testers,
  writeText,
}:
let
  id = "oboonakemofpalcgghocfoadofidjkkk";

  # A CRX is a zip file after a header
  crx = runCommand "extension.crx" { nativeBuildInputs = [ libarchive ]; } ''
    echo '{ "version": "1.2.3" }' > manifest.json
    { printf 'Cr24header'; bsdtar --format=zip -cf - manifest.json; } > "$out"
  '';

  policy =
    (lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [
        (import ../../modules/common sources)
        { programs.nixium.helium.extensions.${id} = { inherit crx; }; }
      ];
    }).config.programs.nixium.helium.allPolicies.ExtensionSettings.${id};
  pin = lib.removeSuffix "/updates.xml" (lib.removePrefix "file://" policy.update_url);
in
testers.testEqualContents {
  assertion = "A package is the only source of its extension";
  expected = writeText "expected.xml" ''
    true
    <gupdate xmlns="http://www.google.com/update2/response" protocol="2.0">
      <app appid="${id}">
        <updatecheck codebase="file://${pin}/extension.crx" version="1.2.3"/>
      </app>
    </gupdate>
  '';
  actual = runCommand "actual.xml" { } ''
    cmp ${crx} ${pin}/extension.crx
    echo ${lib.boolToString policy.override_update_url} > "$out"
    cat ${pin}/updates.xml >> "$out"
  '';
}
