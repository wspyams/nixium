{
  description = "Declarative browsers, with options generated from their source";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    helium = {
      url = "github:oxcl/nix-flake-helium-browser";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    browser-previews = {
      url = "github:nix-community/browser-previews";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      flake = false;
    };
  };

  outputs =
    { nixpkgs, ... }@inputs:
    let
      inherit (nixpkgs) lib;
      sources = { inherit (inputs) helium browser-previews zen-browser; };
      forSystems = systems: f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    import ./modules sources
    // {
      packages = forSystems [ "x86_64-linux" ] (pkgs: {
        generate =
          let
            unfree = import nixpkgs {
              inherit (pkgs.stdenv.hostPlatform) system;
              config.allowUnfree = true;
            };
            arguments = {
              inherit sources;
              pkgs = unfree;
            };
            browsers = import ./browsers { inherit lib; };
          in
          pkgs.callPackage ./generator/package.nix {
            sources = lib.mapAttrs (
              _: browser: browser.source (arguments // { package = browser.package arguments; })
            ) browsers;
            versions = lib.mapAttrs' (
              _: browser: lib.nameValuePair browser.name (lib.getVersion (browser.package arguments))
            ) browsers;
          };
      });

      formatter = forSystems [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ] (pkgs: pkgs.callPackage ./dev/treefmt.nix { });
    };
}
