{ id, specs }:
{ lib, ... }:
{
  imports = [
    ./options.nix
    ./config.nix
    (lib.modules.importApply ./presets.nix {
      inherit id;
      inherit (specs) vendors;
    })
    (lib.modules.importApply ../common/shortcuts.nix {
      inherit specs;
      shortcuts = import ./shortcuts.nix;
    })
  ];
}
