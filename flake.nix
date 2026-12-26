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
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forSystems = systems: f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    import ./modules sources
    // {
      packages = forSystems systems (
        pkgs:
        let
          generator = pkgs.callPackage ./generator/package.nix { };
          command =
            arguments:
            pkgs.writeShellScriptBin "nixium-generate" ''
              exec ${lib.getExe generator} ${arguments} "$@"
            '';
        in
        {
          extension = command "extensions";
        }
        // lib.optionalAttrs (pkgs.stdenv.hostPlatform.system == "x86_64-linux") {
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
            command "browsers ${
              pkgs.writers.writeJSON "sources.json" (
                lib.mapAttrs (
                  _: browser: browser.source (arguments // { package = browser.package arguments; })
                ) browsers
              )
            }"
            // {
              versions = lib.mapAttrs' (
                _: browser: lib.nameValuePair browser.name (lib.getVersion (browser.package arguments))
              ) browsers;
            };
        }
      );

      formatter = forSystems systems (pkgs: pkgs.callPackage ./dev/treefmt.nix { });
    };
}
