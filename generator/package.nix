{
  aws-lc,
  clippy,
  git,
  lib,
  makeWrapper,
  pkg-config,
  rustPlatform,
  sources,
  versions,
  writers,
}:
rustPlatform.buildRustPackage {
  pname = "nixium-generate";
  version = "0";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./Cargo.lock
      ./Cargo.toml
      ./overrides.json
      ./src
    ];
  };
  cargoLock.lockFile = ./Cargo.lock;
  nativeBuildInputs = [
    makeWrapper
    pkg-config
  ];
  buildInputs = [ aws-lc ];
  nativeCheckInputs = [ clippy ];
  preCheck = "cargo clippy --release --offline";
  postInstall = ''
    wrapProgram "$out/bin/nixium-generate" \
      --prefix PATH : ${lib.makeBinPath [ git ]} \
      --add-flags ${writers.writeJSON "sources.json" sources}
  '';
  passthru = { inherit versions; };
  meta.mainProgram = "nixium-generate";
}
