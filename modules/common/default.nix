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
in
{
  imports = [ ./catalog.nix ];

  options.programs.nixium = lib.mapAttrs (
    id: browser:
    let
      specs = specsOf id;
    in
    lib.mkOption {
      type = lib.types.submodule {
        imports = [
          ./options.nix
          (lib.modules.importApply (../. + "/${browser.engine}") { inherit id specs; })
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
      };
      default = { };
      # A manual would list nearly the same options again
      visible = if browser.variantOf == null then true else "shallow";
      description =
        "${browser.name}."
        + lib.optionalString (browser.variantOf != null) (
          " It has nearly the same options as `programs.nixium.${browser.variantOf}`."
        );
    }
  ) (import ../../browsers { inherit lib; });
}
