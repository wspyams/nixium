{
  description = "Checks of nixium, apart so that its users do not get these inputs";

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
    { nixpkgs, self, ... }@inputs:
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
        x86_64-linux = callFor "x86_64-linux" ./checks;
        aarch64-linux = callFor "aarch64-linux" ./checks;
        aarch64-darwin = callFor "aarch64-darwin" ./checks;
      };

      # Not among the checks, because they download every browser or extension
      packages.x86_64-linux = callFor "x86_64-linux" (
        { pkgs, withoutFlakes, ... }:
        let
          arguments = {
            inherit pkgs;
            inherit (withoutFlakes) sources;
          };
          tests = import ./browsers arguments;
          extensions = import ./extensions arguments;
        in
        lib.mapAttrs' (name: lib.nameValuePair "storage-in-${name}") tests
        // lib.mapAttrs' (name: lib.nameValuePair "extension-${name}") extensions
        // {
          extensions = pkgs.linkFarm "extensions" extensions;

          # What the binary cache has. The others are in the one of NixOS, or have a license that does
          # not let us publish them
          browserPackages = pkgs.linkFarm "browser-packages" (
            lib.mapAttrs (_: browser: browser.package arguments) (
              lib.getAttrs [
                "floorp"
                "helium"
                "waterfox"
                "zen"
              ] (import ../browsers { inherit lib; })
            )
          );

          # All that `generator` can do, such as for the catalog: `nix run ./dev#catalog -- --help`
          catalog = pkgs.callPackage ../generator/package.nix { };

          plan = pkgs.writeShellApplication {
            name = "plan";
            runtimeInputs = [
              pkgs.git
              pkgs.jq
            ];
            text = lib.readFile ./ci/plan.sh;
          };
          compare = pkgs.writeShellApplication {
            name = "compare";
            runtimeInputs = [
              pkgs.git
              pkgs.jq
            ];
            runtimeEnv = {
              COMPARE = ./ci/compare.nix;
              NIXPKGS = nixpkgs;
            };
            text = lib.readFile ./ci/compare.sh;
          };
        }
      );

      jobs =
        let
          job = runner: prefix: tests: {
            inherit runner;
            tests = lib.mapAttrs' (name: test: lib.nameValuePair (prefix + name) test.drvPath) tests;
          };
          packages = self.packages.x86_64-linux;
          testsIn =
            engine:
            lib.mapAttrs (name: _: packages."storage-in-${name}") (
              lib.filterAttrs (_: browser: browser.engine == engine) (import ../browsers { inherit lib; })
            );
        in
        {
          x86_64-linux = {
            "Modules (x86_64-linux)" = job "ubuntu-24.04" "checks.x86_64-linux." self.checks.x86_64-linux;
            # Apart, because all browsers do not fit on the disk
            "Browsers (chromium)" = job "ubuntu-24.04" "storage-in-" (testsIn "chromium");
            "Browsers (firefox)" = job "ubuntu-24.04" "storage-in-" (testsIn "firefox");
            Extensions = job "ubuntu-24.04" "" (
              lib.filterAttrs (name: _: lib.hasPrefix "extension-" name) packages
            );
          };
          aarch64-linux."Modules (aarch64-linux)" =
            job "ubuntu-24.04-arm" "checks.aarch64-linux."
              self.checks.aarch64-linux;
          aarch64-darwin."Modules (aarch64-darwin)" =
            job "macos-15" "checks.aarch64-darwin."
              self.checks.aarch64-darwin;
        };
    };
}
