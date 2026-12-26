{ lib }:
file:
(lib.evalModules {
  modules = [
    ./definition.nix
    # As a module it could import others
    { config = if lib.isAttrs file then file else import file; }
  ];
}).config
