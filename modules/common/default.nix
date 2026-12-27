sources:
{
  catalog,
  extensionIndex,
  lib,
  pkgs,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) isLinux;

  specsOf =
    id:
    let
      data = lib.importJSON ../../data/browsers/${id}.json;
      policies = lib.mergeAttrsList (
        map (vendor: (lib.importJSON ../../data/policies/${vendor}.json).policies) data.policies
      );
    in
    {
      inherit (data) preferences localState;
      inherit policies;
      keys = data.keys or [ ];
      features = data.features or { };
      vendors = data.policies;
      aliases = import ./aliases.nix { inherit lib policies; };
    };

  browsers = import ../../browsers { inherit lib; };
  hideRepeated = import ./listing.nix { inherit lib; };

  types = lib.mapAttrs (
    id: browser:
    let
      specs = specsOf id;
    in
    lib.types.submodule {
      imports = [
        ./options.nix
        (lib.modules.importApply (../. + "/${browser.engine}") {
          inherit id specs;
        })
      ];
      _module.args = {
        inherit
          browser
          catalog
          extensionIndex
          id
          pkgs
          sources
          specs
          ;
        unsafe = lib.mkDefault false;
        defaultPackage =
          if browser.linuxOnly && !isLinux then null else browser.package { inherit pkgs sources; };
      };
    }
  ) browsers;
in
{
  imports = [ ./catalog.nix ];

  options.programs.nixium = lib.mapAttrs (
    id: browser:
    lib.mkOption {
      type = if browser.base == id then types.${id} else hideRepeated types.${browser.base} types.${id};
      default = { };
      description =
        "${browser.name}."
        + lib.optionalString (browser.base != id) (
          " Only lists what is different from `programs.nixium.${browser.base}`, most options of which"
          + " work here too."
        );
    }
  ) browsers;
}
