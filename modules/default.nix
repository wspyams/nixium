sources:
let
  mkModule = file: {
    key = "nixium#${baseNameOf file}";
    imports = [
      (import ./common sources)
      file
    ];
  };

  modules = {
    nixosModules.default = mkModule ./platforms/nixos.nix;
    darwinModules.default = mkModule ./platforms/nix-darwin.nix;
    homeModules.default = mkModule ./platforms/home-manager.nix;
    hjemModules.default = mkModule ./platforms/hjem.nix;
  };
in
modules
// {
  unsafe = builtins.mapAttrs (_: module: {
    default.imports = [
      module.default
      ./chromium/unsafe.nix
    ];
  }) modules;
}
