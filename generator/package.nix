{
  aws-lc,
  clippy,
  git,
  lib,
  makeWrapper,
  nix,
  path,
  pkg-config,
  runCommand,
  rustPlatform,
}:
let
  definition = runCommand "nixium-definition" { } ''
    mkdir "$out"
    cp ${../modules/common/catalog.nix} "$out/catalog.nix"
    cp ${../modules/common/definition.nix} "$out/definition.nix"
    cp ${../modules/common/read-definition.nix} "$out/read-definition.nix"
    cp ${../modules/common/values.nix} "$out/values.nix"
    cp -r ${path + "/lib"} "$out/lib"
    echo 'import ./read-definition.nix { lib = import ./lib; }' > "$out/default.nix"
  '';
in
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
  nativeCheckInputs = [
    clippy
    nix
  ];
  preCheck = "cargo clippy --release --offline --all-targets";
  env = {
    NIXIUM_DEFINITION = definition;
    NIX_REMOTE = "dummy://";
  };
  postInstall = ''
    wrapProgram "$out/bin/nixium-generate" \
      --prefix PATH : ${lib.makeBinPath [ git ]} \
      --set NIXIUM_DEFINITION ${definition}
  '';
  meta.mainProgram = "nixium-generate";
}
