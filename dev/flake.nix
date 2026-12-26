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
        (if lib.isFunction file then file else import file) {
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

      # Not among the checks, because they download every browser or extension
      packages.x86_64-linux = callFor "x86_64-linux" (
        { pkgs, withoutFlakes, ... }:
        let
          arguments = {
            inherit pkgs;
            inherit (withoutFlakes) sources;
          };
          browsers = import ../browsers { inherit lib; };
          tests = import ./browsers arguments;
          extensions = import ./extensions arguments;
        in
        lib.mapAttrs' (name: lib.nameValuePair "storage-in-${name}") tests
        // lib.genAttrs' [ "chromium" "firefox" ] (
          engine:
          lib.nameValuePair "storage-in-${engine}-browsers" (
            pkgs.linkFarm "storage-in-${engine}-browsers" (
              lib.filterAttrs (name: _: browsers.${name}.engine == engine) tests
            )
          )
        )
        // lib.mapAttrs' (name: lib.nameValuePair "extension-${name}") extensions
        // {
          extensions = pkgs.linkFarm "extensions" extensions;

          # What `generator` can do for the catalog: `nix run ./dev#catalog -- --help`
          catalog = pkgs.callPackage ../generator/package.nix { };
        }
      );
    };
}
