{
  inputs,
  lib,
  nixium,
  pkgs,
  withoutFlakes,
}:
let
  inherit (inputs) home-manager hjem;

  nixos =
    modules:
    (lib.nixosSystem {
      modules = modules ++ [
        {
          nixpkgs.pkgs = pkgs;
          system.stateVersion = lib.trivial.release;
          users.users.alice.isNormalUser = true;
        }
      ];
    }).config;
  home = {
    home.stateVersion = lib.trivial.release;
  };
  chromium = lib.filterAttrs (_: browser: browser.engine == "chromium") (
    import ../../browsers { inherit lib; }
  );
  policies = config: config.environment.etc."brave/policies/managed/nixium-brave.json".source;

  system = nixos [
    nixium.nixosModules.default
    ./example.nix
  ];
  systemWithoutFlakes = nixos [
    withoutFlakes.nixosModules.default
    ./example.nix
  ];
  unsafe = nixos [
    nixium.unsafe.nixosModules.default
    ./example.nix
    {
      programs.nixium.brave.extensions.oboonakemofpalcgghocfoadofidjkkk.storage.indexedDB.a.b.c = 1;
    }
  ];
  withHomeManager = nixos [
    home-manager.nixosModules.default
    nixium.nixosModules.default
    {
      home-manager.users.alice.imports = [
        nixium.homeModules.default
        ./example.nix
        home
      ];
    }
  ];
  withHjem = nixos [
    hjem.nixosModules.default
    nixium.nixosModules.default
    {
      hjem.extraModules = [ nixium.hjemModules.default ];
      hjem.users.alice.imports = [ ./example.nix ];
    }
  ];
  hjemAlone = nixos [
    hjem.nixosModules.default
    {
      hjem.extraModules = [ nixium.hjemModules.default ];
      hjem.users.alice.imports = [ ./example.nix ];
    }
  ];
  withFirefoxOfNixos = nixos [
    nixium.nixosModules.default
    {
      programs.firefox.enable = true;
      programs.nixium.firefox = {
        enable = true;
        policies.DisableTelemetry = true;
      };
    }
  ];
  homeManagerAlone =
    (home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        nixium.homeModules.default
        ./example.nix
        home
        {
          home = {
            username = "alice";
            homeDirectory = "/home/alice";
          };
        }
      ];
    }).config;
in
{
  launcher = pkgs.callPackage ./launcher.nix { inherit (withoutFlakes) sources; };
  presets = pkgs.callPackage ./presets.nix { inherit (withoutFlakes) sources; };
  extension = pkgs.callPackage ./extension.nix { inherit (withoutFlakes) sources; };
  storage = pkgs.callPackage ./storage.nix { };
  indexeddb = pkgs.callPackage ./indexeddb.nix { };
  firefox = pkgs.callPackage ./firefox.nix { inherit (withoutFlakes) sources; };

  modules =
    assert policies system == policies systemWithoutFlakes;
    assert policies system == policies unsafe;
    assert policies system == policies withHomeManager;
    assert policies system == policies withHjem;

    assert withHomeManager.home-manager.users.alice.warnings == [ ];
    assert lib.length homeManagerAlone.warnings == lib.length (lib.attrNames chromium);
    # The policies of Firefox do nothing next to the file that this option writes
    assert lib.length withFirefoxOfNixos.warnings == 1;
    assert lib.length hjemAlone.hjem.users.alice.warnings == lib.length homeManagerAlone.warnings;
    pkgs.linkFarm "nixium-modules" {
      etc = system.system.build.etc;
      home-manager = homeManagerAlone.home-files;
      home-manager-packages = withHomeManager.home-manager.users.alice.home.path;
      hjem = pkgs.writeText "hjem-files.json" (
        builtins.toJSON (lib.mapAttrs (_: f: f.source) hjemAlone.hjem.users.alice.xdg.config.files)
      );
    };

  formatting =
    pkgs.runCommand "nixium-formatting"
      { nativeBuildInputs = [ nixium.formatter.${pkgs.stdenv.hostPlatform.system} ]; }
      ''
        cp -r --no-preserve=mode ${../..} source
        cd source
        treefmt --ci
        touch "$out"
      '';
}
