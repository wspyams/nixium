{
  inputs,
  lib,
  nixium,
  pkgs,
  ...
}:
let
  inherit (inputs)
    home-manager
    hjem
    nix-darwin
    ;

  darwin =
    modules:
    (nix-darwin.lib.darwinSystem {
      modules = modules ++ [
        nixium.darwinModules.default
        {
          nixpkgs.pkgs = pkgs;
          system.stateVersion = 6;
          system.primaryUser = "alice";
          users.users.alice.home = "/Users/alice";
        }
      ];
    }).system;
in
{
  nix-darwin = darwin [ ./example.nix ];
  nix-darwin-home-manager = darwin [
    home-manager.darwinModules.default
    {
      home-manager.users.alice = {
        imports = [
          nixium.homeModules.default
          ./example.nix
        ];
        home.stateVersion = lib.trivial.release;
      };
    }
  ];
  nix-darwin-hjem = darwin [
    hjem.darwinModules.default
    {
      hjem.extraModules = [ nixium.hjemModules.default ];
      hjem.users.alice.imports = [ ./example.nix ];
    }
  ];
}
