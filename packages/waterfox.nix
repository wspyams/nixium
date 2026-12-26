{
  adwaita-icon-theme,
  alsa-lib,
  autoPatchelfHook,
  curl,
  dbus-glib,
  fetchurl,
  gtk3,
  lib,
  libva,
  libxtst,
  patchelfUnstable,
  pciutils,
  pipewire,
  stdenv,
  wrapGAppsHook3,
}:
let
  inherit (lib.importJSON ../data/waterfox.json) sha512 version;
  inherit (stdenv.hostPlatform) system;
  directories = {
    x86_64-linux = "Linux_x86_64";
    aarch64-linux = "Linux_aarch64";
  };
  libName = "waterfox-${version}";
in
stdenv.mkDerivation {
  pname = "waterfox-unwrapped";
  inherit version;
  src = fetchurl {
    url = "https://cdn.waterfox.com/waterfox/releases/${version}/${directories.${system}}/waterfox-${version}.tar.bz2";
    sha512 = sha512.${system};
  };

  nativeBuildInputs = [
    autoPatchelfHook
    patchelfUnstable
    wrapGAppsHook3
  ];
  buildInputs = [
    adwaita-icon-theme
    alsa-lib
    dbus-glib
    gtk3
    libxtst
  ];
  runtimeDependencies = [
    curl
    libva.out
    pciutils
  ];
  appendRunpaths = [ "${pipewire}/lib" ];
  # The browser finds its relocations by their offsets
  patchelfFlags = [ "--no-clobber-old-sections" ];

  installPhase = ''
    runHook preInstall
    rm -r icons updater updater.ini update-settings.ini
    mkdir -p "$out/bin" "$out/lib"
    cp -r . "$out/lib/${libName}"
    ln -s "$out/lib/${libName}/waterfox" "$out/bin/waterfox"
    runHook postInstall
  '';

  passthru = {
    inherit gtk3 libName;
    applicationName = "Waterfox";
    binaryName = "waterfox";
    withFFmpeg = true;
    withGSSAPI = true;
  };

  meta = {
    description = "Web browser based on Firefox ESR, with tree tabs and a content blocker";
    homepage = "https://www.waterfox.com/";
    changelog = "https://www.waterfox.com/releases/${version}/";
    license = lib.licenses.mpl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = lib.attrNames directories;
    mainProgram = "waterfox";
  };
}
