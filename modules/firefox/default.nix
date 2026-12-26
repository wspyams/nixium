{ id, specs }:
{ lib, ... }:
let
  containers = import ./containers.nix { inherit id lib; };
in
{
  imports = [
    ./options.nix
    ./config.nix
    ./cookies.nix
    containers
    ./css.nix
    (lib.modules.importApply ./features.nix { inherit specs; })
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
  ]
  ++ lib.optional (id == "zen") (lib.modules.importApply ./zen.nix { inherit specs; })
  ++ lib.optional (id == "floorp") ./workspaces.nix;
}
