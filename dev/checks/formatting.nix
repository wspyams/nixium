{
  formatter,
  lib,
  runCommand,
}:
let
  isFormatted =
    file:
    lib.any file.hasExt [
      "nix"
      "rs"
      "sh"
      "yml"
    ];
  source = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.fileFilter isFormatted ../..;
  };
in
runCommand "nixium-formatting" { nativeBuildInputs = [ formatter ]; } ''
  cp -r --no-preserve=mode ${source} source
  cd source
  treefmt --ci
  touch "$out"
''
