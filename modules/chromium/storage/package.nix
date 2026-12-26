{
  leveldb,
  nlohmann_json,
  stdenv,
}:
stdenv.mkDerivation {
  name = "nixium-storage";
  src = ./storage.cc;
  dontUnpack = true;
  buildInputs = [
    leveldb
    nlohmann_json
  ];
  buildPhase = ''
    runHook preBuild
    $CXX -std=c++20 -O2 -Wall -Wextra "$src" -lleveldb -o nixium-storage
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    install -D nixium-storage -t "$out/bin"
    runHook postInstall
  '';
  meta.mainProgram = "nixium-storage";
}
