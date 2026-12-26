{ shortcuts, specs }:
{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  inherit
    (import ./settings.nix {
      inherit lib;
      json = pkgs.formats.json { };
    })
    toType
    ;

  switch = [
    "off"
    "on"
  ];

  mkShortcut =
    set: name:
    { key, description }:
    let
      spec = specs.${set}.${key} or { type = "boolean"; };
      names = lib.attrNames (spec.names or { });
      path = lib.splitString "." name;
    in
    {
      options = lib.setAttrByPath path (
        lib.mkOption {
          type = lib.types.nullOr (
            if names == switch then
              lib.types.bool
            else if names != [ ] then
              lib.types.enum names
            else
              toType spec
          );
          default = null;
          description =
            "${description} Sets `${set}.\"${key}\"`."
            + lib.optionalString (set == "policies") " It cannot be changed in the browser.";
        }
      );
      config = lib.mkIf (lib.getAttrFromPath path config != null) {
        ${set}.${key} = lib.mkDerivedConfig (lib.getAttrFromPath path options) (
          value:
          if names != switch then
            value
          else if value then
            "on"
          else
            "off"
        );
      };
    };

  modules = lib.concatLists (
    lib.mapAttrsToList (
      set: entries:
      lib.mapAttrsToList (
        name: entry:
        mkShortcut set name {
          key = lib.head entry;
          description = lib.last entry;
        }
      ) (lib.filterAttrs (_: entry: (specs.${set} // specs.aliases) ? ${lib.head entry}) entries)
    ) shortcuts
  );
in
{
  options = lib.foldl' lib.recursiveUpdate { } (map (module: module.options) modules);
  config = lib.mkMerge (map (module: module.config) modules);
}
