sources:
let
  mkModule = file: {
    key = "nixium#${baseNameOf file}";
    imports = [
      (import ./common sources)
      file
    ];
  };
in
{
  nixosModules.default = mkModule ./platforms/nixos.nix;
  darwinModules.default = mkModule ./platforms/nix-darwin.nix;
  homeModules.default = mkModule ./platforms/home-manager.nix;
  hjemModules.default = mkModule ./platforms/hjem.nix;
}
