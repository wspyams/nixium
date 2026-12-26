{
  config,
  lib,
  pkgs,
  ...
}:
let
  nixium = import ../lib.nix { inherit lib; };
  policies = nixium.machine config (
    browser:
    browser.allPolicies
    // lib.optionalAttrs (browser.managedStorage != { }) {
      "3rdparty".extensions = browser.managedStorage;
    }
  );
in
{
  warnings =
    nixium.crxWarnings config.programs.nixium
    ++ nixium.policyFileWarnings config.programs.nixium config;
  environment.systemPackages = nixium.packages config.programs.nixium;
  environment.etc = lib.mapAttrs' (
    id: value:
    lib.nameValuePair "${nixium.browsers.${id}.policyDir}/managed/nixium-${id}.json" {
      source = (pkgs.formats.json { }).generate "nixium-${id}-policies.json" value;
    }
  ) policies;
}
