{
  description = "Checks of nixium, apart so that its users do not get these inputs";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hjem = {
      url = "github:feel-co/hjem";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, ... }@inputs:
    let
      withoutFlakes = import ../default.nix;
      nixium = (import ../flake.nix).outputs (withoutFlakes.sources // { inherit nixpkgs; });
      inherit (nixpkgs) lib;
      callFor =
        system: file:
        import file {
          inherit
            inputs
            lib
            nixium
            withoutFlakes
            ;
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
        };
    in
    {
      checks = {
        x86_64-linux = callFor "x86_64-linux" ./checks/linux.nix;
        aarch64-linux = callFor "aarch64-linux" ./checks/linux.nix;
        aarch64-darwin = callFor "aarch64-darwin" ./checks/darwin.nix;
      };
    };
}
