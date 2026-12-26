sources:
{ lib, pkgs, ... }:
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
      vendors = data.policies;
      aliases = import ./aliases.nix { inherit lib policies; };
    };
in
{
  options.programs.nixium = lib.mapAttrs (
    id: browser:
    let
      specs = specsOf id;
    in
    lib.mkOption {
      type = lib.types.submodule {
        imports = [
          ./options.nix
          ./config.nix
          (lib.modules.importApply ./presets.nix {
            inherit id;
            inherit (specs) vendors;
          })
          (lib.modules.importApply ./shortcuts.nix { inherit specs; })
        ];
        _module.args = {
          inherit
            browser
            id
            pkgs
            specs
            ;
          defaultPackage =
            if browser.linuxOnly && !isLinux then null else browser.package { inherit pkgs sources; };
        };
      };
      default = { };
      description = "${browser.name}.";
    }
  ) (import ../../browsers { inherit lib; });
}
