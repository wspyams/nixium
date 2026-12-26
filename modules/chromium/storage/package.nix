{
  name ? "storage",
  leveldb,
  lib,
  nlohmann_json,
  snappy,
  sqlite,
  stdenv,
}:
stdenv.mkDerivation {
  name = "nixium-${name}";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions (
      [
        ./storage.h
        (./. + "/${name}.cc")
      ]
      ++ lib.optional (name != "storage") ./text.h
    );
  };
  buildInputs = [
    leveldb
    nlohmann_json
  ]
  ++ lib.optional (name == "cookies") sqlite
  ++ lib.optional (name == "indexeddb") snappy;
  buildPhase = ''
    runHook preBuild
    $CXX -std=c++20 -O2 -Wall -Wextra ${name}.cc -lleveldb ${
      {
        cookies = "-lsqlite3";
        indexeddb = "-lsnappy";
      }
      .${name} or ""
    } \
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
