{
  indexedDB ? false,
  leveldb,
  lib,
  nlohmann_json,
  snappy,
  stdenv,
}:
let
  name = if indexedDB then "indexeddb" else "storage";
in
stdenv.mkDerivation {
  name = "nixium-${name}";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./storage.h
      (./. + "/${name}.cc")
    ];
  };
  buildInputs = [
    leveldb
    nlohmann_json
  ]
  ++ lib.optional indexedDB snappy;
  buildPhase = ''
    runHook preBuild
    $CXX -std=c++20 -O2 -Wall -Wextra ${name}.cc -lleveldb ${lib.optionalString indexedDB "-lsnappy"} \
      -o nixium-${name}
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    install -D nixium-${name} -t "$out/bin"
    runHook postInstall
  '';
  meta.mainProgram = "nixium-${name}";
}
