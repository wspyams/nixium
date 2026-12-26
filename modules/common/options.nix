{
  browser,
  id,
  lib,
  pkgs,
  specs,
  ...
}:
let
  inherit (lib) mkOption types;
  json = pkgs.formats.json { };
  inherit (import ./settings.nix { inherit lib json; })
    mkAliases
    mkExtra
    mkInternal
    mkOptions
    mkSettings
    ;

  # Chromium browsers can read the policies from the same directory
  others = lib.filterAttrs (
    other:
    { engine, policyDir, ... }:
    other != id && engine == "chromium" && policyDir == browser.policyDir
  ) (import ../../browsers { inherit lib; });
in
{
  options = {
    enable = lib.mkEnableOption browser.name;

    policies =
      mkSettings specs.policies "Policies. They apply to every profile and ${
        lib.optionalString (browser.engine == "firefox") "most "
      }cannot be changed in the browser.${
        lib.optionalString (others != { })
          " On Linux, they also apply to ${
             lib.concatMapAttrsStringSep " and " (_: other: other.name) others
           }, like the bookmarks and search engines."
      }"
      // {
        type = types.submodule [
          { options = mkOptions specs.policies; }
          (mkAliases specs)
        ];
      };
    extraPolicies = mkExtra "Policies without an option in `policies`.";

    allPolicies = mkInternal (types.attrsOf json.type);
  };
}
