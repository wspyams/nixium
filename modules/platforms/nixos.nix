{
  config,
  lib,
  pkgs,
  ...
}:
let
  nixium = import ../lib.nix { inherit lib; };
  json = pkgs.formats.json { };
  policies = nixium.machine config (
    browser:
    browser.allPolicies
    // lib.optionalAttrs (browser.managedStorage != { }) {
      "3rdparty".extensions = browser.managedStorage;
    }
  );
  files =
    level:
    lib.mapAttrs' (
      id: value:
      lib.nameValuePair "${nixium.browsers.${id}.policyDir}/${level}/nixium-${id}.json" {
        source = json.generate "nixium-${id}-policies.json" value;
      }
    );
in
{
  warnings =
    nixium.extensionWarnings {
      cfg = config.programs.nixium;
      isDarwin = false;
    }
    ++ nixium.vivaldiWarnings config.programs.nixium
    ++ nixium.policyFileWarnings config.programs.nixium config;
  environment.systemPackages = nixium.packages config.programs.nixium;
  environment.etc = lib.mkMerge [
    (files "managed" policies)
    (files "recommended" (nixium.recommended config))
  ];
  programs.nixium = nixium.searchResets config;
}
