{
  description = "Declarative browsers, with options generated from their source";

  nixConfig = {
    extra-substituters = [
      "https://nixium.cachix.org"
      "https://nix-community.cachix.org"
    ];
    extra-trusted-public-keys = [
      "nixium.cachix.org-1:4oUyDNpsp/YOKD5qrHs+UuNLRyhgeL4rebshFmhZVlE="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    ];
  };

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
    firefox-nightly = {
      url = "github:nix-community/flake-firefox-nightly";
      flake = false;
    };
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      flake = false;
    };
    floorp = {
      url = "github:Floorp-Projects/Floorp-Nix";
      flake = false;
    };
    chromium-web-store = {
      url = "github:NeverDecaf/chromium-web-store";
      flake = false;
    };
  };

  outputs =
    { nixpkgs, ... }@inputs:
    let
      inherit (nixpkgs) lib;
      sources = {
        inherit (inputs)
          helium
          browser-previews
          firefox-nightly
          zen-browser
          floorp
          chromium-web-store
          ;
      };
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
            description: arguments:
            lib.addMetaAttrs
              {
                inherit description;
                license = lib.licenses.mit;
              }
              (
                pkgs.writeShellScriptBin "nixium-generate" ''
                  exec ${lib.getExe generator} ${arguments} "$@"
                ''
              );
        in
        {
          extension = command "Write the options for the settings of an extension" "extensions";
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
            command "Write the options of the browsers from their source" "browsers ${
              pkgs.writers.writeJSON "sources.json" (
                lib.mapAttrs (
                  _: browser: browser.source (arguments // { package = browser.package arguments; })
                ) browsers
              )
            }"
            // {
              versions =
                lib.mapAttrs' (
                  _: browser: lib.nameValuePair browser.name (lib.getVersion (browser.package arguments))
                ) browsers
                // {
                  # With its hash, because the package could change without a new version
                  "Chromium Web Store" =
                    let
                      source = inputs.chromium-web-store;
                      hash = builtins.hashFile "sha256" "${source}/Chromium Web Store.crx";
                    in
                    "${(lib.importJSON "${source}/src/manifest.json").version} (${lib.substring 0 7 hash})";
                };
            };
        }
      );

      formatter = forSystems systems (pkgs: pkgs.callPackage ./dev/treefmt.nix { });
    };
}
