{
  inputs,
  lib,
  nixium,
  pkgs,
  ...
}:
let
  codeAfter =
    start: end: text:
    lib.concatMap (
      section:
      map (block: {
        title = lib.head (lib.splitString end section);
        code = lib.head (lib.splitString "\n```\n" block);
      }) (lib.tail (lib.splitString "\n```nix\n" section))
    ) (lib.tail (lib.splitString start text));
  readme = lib.splitString "\n## Install\n" (lib.readFile ../../README.md);
  installs = codeAfter "<summary><strong>" "</strong>" (lib.last readme);
  pages = [
    "\n## README\n${lib.head readme}"
  ]
  ++ map lib.readFile (lib.filesystem.listFilesRecursive ../../docs);
  examples = lib.partition (example: !lib.hasInfix "(alpha" example.title) (
    lib.concatMap (
      page: codeAfter "\n## " "\n" (lib.replaceStrings [ "\n### " ] [ "\n## " ] page)
    ) pages
  );

  files =
    lib.genAttrs [
      "./interface.css"
      "./kagi.age"
      "./keepassxc-browser.crx"
      "./my-mod"
      "./ublock-origin.xpi"
      "./work.css"
    ] (_: "${../../LICENSE}")
    // {
      "./example.user.js" = builtins.toFile "example.user.js" ''
        // ==UserScript==
        // @name Example
        // @require https://code.jquery.com/jquery-3.7.1.min.js
        // ==/UserScript==
      '';
      "./github.user.less" = builtins.toFile "github.user.less" ''
        /* ==UserStyle==
        @name Example
        @updateURL https://example.org/github.user.less
        @var select accentColor "Accent" ["blue:Blue*", "mauve:Mauve"]
        ==/UserStyle== */
      '';
      "./jquery.js" = "${../../LICENSE}";
      "./librezam.nix" = "${./options/definitions}/example.nix";
      librezam = "example";
    };
  agenix = builtins.toFile "agenix.nix" ''
    { lib, ... }:
    {
      options.age.secrets = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
          freeformType = lib.types.attrsOf lib.types.raw;
          options.path = lib.mkOption { default = "/run/agenix/secret"; };
        });
      };
    }
  '';

  notOnDarwin = [
    "Chromium" # only for Linux in nixpkgs, like Vivaldi
    "A fixed version" # refused by the module
    "Floorp" # only for Linux, like Waterfox
    "Mods" # of Zen
    "Vivaldi"
    "Waterfox"
    "Zen"
    "ungoogled-chromium" # its extensions are refused
  ];

  modulesOf =
    install:
    map (
      { title, code }:
      let
        browser = builtins.toFile "${lib.strings.sanitizeDerivationName title}.nix" (
          lib.replaceStrings (lib.attrNames files) (lib.attrValues files) code
        );
      in
      builtins.toFile "configuration.nix" (
        lib.replaceStrings [ "./browser.nix" ] [ "${browser} ${agenix}" ]
          (lib.findFirst (
            entry: entry.title == install
          ) (throw "README.md does not say how to install it with ${install}") installs).code
      )
    );

  nixos =
    nixium: modules:
    (lib.nixosSystem {
      specialArgs.inputs = { inherit nixium; };
      modules = modules ++ [
        {
          boot.isContainer = true; # needs no disk
          nixpkgs.hostPlatform = "x86_64-linux";
          system.stateVersion = lib.trivial.release;
          users.users.sam.isNormalUser = true;
        }
      ];
    }).config;

  systems = {
    NixOS = nixos nixium (modulesOf "NixOS" examples.right);
    "the unsafe modules" = nixos nixium.unsafe (modulesOf "NixOS" examples.wrong);
    "Home Manager" = nixos nixium (
      modulesOf "Home Manager" examples.right
      ++ [
        inputs.home-manager.nixosModules.default
        { home-manager.users.sam.home.stateVersion = lib.trivial.release; }
      ]
    );
    # As the README says, `nixpkgs.config` is set in the configuration of the system
    hjem = nixos nixium (
      modulesOf "hjem" (
        map (
          example:
          example
          // {
            code = lib.replaceStrings [ "nixpkgs.config.allowUnfree = true;" ] [ "" ] example.code;
          }
        ) examples.right
      )
      ++ [
        inputs.hjem.nixosModules.default
        { nixpkgs.config.allowUnfree = true; }
      ]
    );
    nix-darwin =
      (inputs.nix-darwin.lib.darwinSystem {
        specialArgs.inputs = { inherit nixium; };
        modules =
          modulesOf "nix-darwin" (lib.filter (example: !lib.elem example.title notOnDarwin) examples.right)
          ++ [
            {
              nixpkgs.hostPlatform = "aarch64-darwin";
              system.stateVersion = 6;
            }
          ];
      }).config;
  };

  inherit (import ../../modules/lib.nix { inherit lib; }) packages;
  evaluate =
    name: system:
    builtins.addErrorContext "while evaluating the examples with ${name}" (
      map (
        config:
        let
          failed = lib.filter (assertion: !assertion.assertion) config.assertions;
          messages = map (assertion: assertion.message) failed ++ config.warnings;
        in
        lib.throwIf (messages != [ ]) (lib.concatLines messages) (
          map (package: package.drvPath) (packages config.programs.nixium)
        )
      ) ([ system ] ++ lib.attrValues (system.home-manager.users or { } // system.hjem.users or { }))
    );
in
lib.deepSeq (lib.mapAttrs evaluate systems) pkgs.emptyFile
