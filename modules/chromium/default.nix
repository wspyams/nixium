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
  ]
  # Edge does not have this policy, and Vivaldi 8.3 crashes with it
  ++ lib.optional (specs.policies ? SiteSearchSettings && id != "vivaldi") ./search.nix;
}
