{
  inputs,
  lib,
  nixium,
  pkgs,
  withoutFlakes,
}@arguments:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin isx86_64 system;
  checks = import ./lib.nix {
    inherit inputs lib pkgs;
    inherit (withoutFlakes) sources;
  };
  call = file: pkgs.callPackage file { inherit checks; };
in
if isDarwin then
  import ./systems/darwin.nix arguments
else
  {
    systems = import ./systems/linux.nix (arguments // { inherit checks; });

    # What the options accept, and what becomes of them
    refusals = call ./options/refusals.nix;
    presets = call ./options/presets.nix;
    firefox = call ./options/firefox.nix;
    extensions = call ./options/extensions.nix;
    contents = call ./options/contents.nix;
    listing = call ./options/listing.nix;

    # What happens when a browser based on Chromium starts
    launcher = call ./chromium/launcher.nix;
    pinned-extension = call ./chromium/pinned-extension.nix;
    external-extensions = call ./chromium/external-extensions.nix;

    # What is written into the data of a browser
    extension-storage = call ./storage/extension;
    indexeddb = call ./storage/indexeddb;
    localstorage = call ./storage/localstorage;
    cookies = call ./storage/cookies;

    scripts = pkgs.runCommand "nixium-scripts" { } ''
      ${checks.vitest "feature zen"}
      touch "$out"
    '';
  }
  // lib.optionalAttrs isx86_64 {
    formatting = pkgs.callPackage ./formatting.nix { formatter = nixium.formatter.${system}; };
    documentation = import ./documentation.nix arguments;
  }
