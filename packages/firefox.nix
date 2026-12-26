{ pkgs, sources }:
{ branch, name }:
let
  inherit (pkgs) lib;
  system =
    {
      x86_64-linux = "linux-x86_64";
      aarch64-linux = "linux-aarch64";
    }
    .${pkgs.stdenv.hostPlatform.system};
  data = (lib.importJSON "${sources.firefox-nightly}/latest.json").${system}.${branch};
  browser = pkgs.callPackage (import "${sources.firefox-nightly}/package.nix" {
    inherit branch name;
    inherit (data) version;
    src = pkgs.fetchurl { inherit (data) hash url; };
  }) { };
  wrapped = pkgs.wrapFirefox browser {
    # The builds of several weeks have the same version
    version = data.version + lib.optionalString (data ? date) "-${lib.substring 0 10 data.date}";
    extraPolicies.DisableAppUpdate = true;
  };
in
# The wrapper lets all builds share their profiles, and Firefox does not start with one that a newer
# version has used
wrapped.overrideAttrs (old: {
  makeWrapperArgs = old.makeWrapperArgs ++ [
    "--run"
    ''export MOZ_APP_DATA="''${XDG_CONFIG_HOME:-$HOME/.config}/mozilla/firefox-${branch}"''
  ];
})
