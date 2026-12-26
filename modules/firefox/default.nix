{ id, specs }:
{ lib, ... }:
{
  imports = [
    ./options.nix
    ./config.nix
    ./css.nix
    ./search.nix
    (lib.modules.importApply ../common/bookmarks.nix { inherit specs; })
    (lib.modules.importApply ../common/presets.nix {
      inherit id;
      inherit (import ./presets.nix { inherit lib specs; }) overruled presets;
      sets = [
        "presetPolicies"
        "preferences"
      ];
      vendors = [ "firefox" ];
    })
    (lib.modules.importApply ./shortcuts.nix { inherit id specs; })
  ];
}
