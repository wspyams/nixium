{ lib }:
let
  files = lib.filterAttrs (name: _: name != "default.nix" && lib.hasSuffix ".nix" name) (
    builtins.readDir ./.
  );
in
lib.mapAttrs' (
  file: _:
  let
    browser = import (./. + "/${file}");
  in
  lib.nameValuePair (lib.removeSuffix ".nix" file) (
    {
      engine = "chromium";
      # The browser that a manual lists the shared options with
      base = browser.engine or "chromium";
      linuxOnly = false;
      userExtensions = true;
      installsFromPolicies = true;
      updateUrl = "https://clients2.google.com/service/update2/crx";
      flagsArgument = "commandLineArgs";
    }
    // browser
  )
) files
