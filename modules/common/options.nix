{
  browser,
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
in
{
  options = {
    enable = lib.mkEnableOption browser.name;

    policies =
      mkSettings specs.policies "Policies. They apply to every profile and ${
        lib.optionalString (browser.engine == "firefox") "most "
      }cannot be changed in the browser."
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
