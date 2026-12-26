{ lib }:
let
  files = lib.filterAttrs (name: _: name != "default.nix" && lib.hasSuffix ".nix" name) (
    builtins.readDir ./.
  );
in
lib.mapAttrs' (
  file: _:
  lib.nameValuePair (lib.removeSuffix ".nix" file) (
    {
      engine = "chromium";
      linuxOnly = false;
      userExtensions = true;
      crx = true;
      flagsArgument = "commandLineArgs";
    }
    // import (./. + "/${file}")
  )
) files
