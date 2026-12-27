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
      variantOf = null;
      linuxOnly = false;
      userExtensions = true;
      installsFromPolicies = true;
      updateUrl = "https://clients2.google.com/service/update2/crx";
      flagsArgument = "commandLineArgs";
    }
    // import (./. + "/${file}")
  )
) files
