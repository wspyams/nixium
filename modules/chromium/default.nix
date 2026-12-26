{ id, specs }:
{ lib, ... }:
let
  containers = import ./containers.nix { inherit lib specs; };
in
{
  imports = [
    ./options.nix
    ./config.nix
    ./cookies.nix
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
  ++ containers.modules
  # Edge does not have this policy, and Vivaldi 8.3 crashes with it
  ++ lib.optional (specs.policies ? SiteSearchSettings && id != "vivaldi") ./search.nix
  ++ lib.optional (id == "ungoogled-chromium") ./web-store.nix;
}
