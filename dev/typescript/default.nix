{
  importNpmLock,
  lib,
  nodejs,
  stdenv,
}:
let
  # A package that is only for other systems would be downloaded too
  inherit (stdenv.hostPlatform.node) arch platform;
  isUsed =
    _: package:
    lib.elem platform package.os or [ platform ]
    && lib.elem arch package.cpu or [ arch ]
    && lib.elem "glibc" package.libc or [ "glibc" ];
  lock = lib.importJSON ./package-lock.json;
in
stdenv.mkDerivation {
  name = "nixium-typescript";
  src = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../modules/firefox/scripts
      ../browsers/extension.ts
      ./cookie.test.ts
      ./feature.test.ts
      ./localstorage.test.ts
      ./merge.test.ts
      ./record.test.ts
      ./package.json
      ./package-lock.json
      ./tsconfig.json
      ./zen.test.ts
    ];
  };

  npmRoot = "dev/typescript";
  npmDeps = importNpmLock {
    npmRoot = ./.;
    packageLock = lock // {
      packages = lib.filterAttrs isUsed lock.packages;
    };
  };
  npmRebuildFlags = [ "--ignore-scripts" ];
  nativeBuildInputs = [
    importNpmLock.npmConfigHook
    nodejs
  ];

  buildPhase = ''
    runHook preBuild
    dev/typescript/node_modules/.bin/tsc --project dev/typescript
    runHook postBuild
  '';
  installPhase = "cp -r . $out";
}
