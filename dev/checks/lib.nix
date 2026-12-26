{
  inputs,
  lib,
  pkgs,
  sources,
}:
let
  typescript = "${pkgs.callPackage ../typescript { }}/dev/typescript";
in
rec {
  evaluateWith =
    {
      modules ? [ ],
      packages ? pkgs,
      source ? ../..,
    }:
    settings:
    lib.evalModules {
      specialArgs.pkgs = packages;
      modules = [
        (import (source + "/modules/common") sources)
        { programs.nixium = settings; }
      ]
      ++ modules;
    };
  evaluate = settings: (evaluateWith { } settings).config.programs.nixium;

  compare =
    cases:
    let
      failures = lib.debug.runTests (lib.mapAttrs' (name: lib.nameValuePair "test ${name}") cases);
      describe =
        {
          name,
          expected,
          result,
        }:
        "${lib.removePrefix "test " name}: expected ${lib.generators.toPretty { } expected}, but got ${
          lib.generators.toPretty { } result
        }";
    in
    lib.throwIf (failures != [ ]) (lib.concatMapStringsSep "\n" describe failures) pkgs.emptyFile;

  vitest =
    names: "HOME=$PWD ${typescript}/node_modules/.bin/vitest run --root ${typescript} ${names}";

  storageTool =
    name: lib.getExe (pkgs.callPackage ../../modules/chromium/storage/package.nix { inherit name; });
  pythonWithLevelDB = pkgs.python3.withPackages (python: [ python.plyvel ]);

  # A CRX is a zip file after a header
  crx = pkgs.runCommand "extension.crx" { nativeBuildInputs = [ pkgs.libarchive ]; } ''
    echo '{ "version": "1.2.3" }' > manifest.json
    { printf 'Cr24header'; bsdtar --format=zip -cf - manifest.json; } > "$out"
  '';

  withoutUnfree = import inputs.nixpkgs { inherit (pkgs.stdenv.hostPlatform) system; };
}
