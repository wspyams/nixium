{ id, specs }:
{ lib, ... }:
{
  imports = [
    ./options.nix
    ./config.nix
    (lib.modules.importApply ../common/bookmarks.nix { inherit specs; })
    (lib.modules.importApply ../common/presets.nix {
      inherit id;
      inherit (specs) vendors;
      inherit (import ./presets.nix) overruled presets;
      sets = [
        "policies"
        "localState"
      ];
    })
    (lib.modules.importApply ../common/shortcuts.nix {
      inherit specs;
      shortcuts = import ./shortcuts.nix;
    })
  ];
}
