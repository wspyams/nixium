{ lib, ... }:
let
  inherit (lib) mkOption types;
  inherit (import ../../common/values.nix { inherit lib; }) value;
in
{
  options.storage.indexedDB = mkOption {
    type = types.nullOr (types.attrsOf (types.attrsOf (types.attrsOf value)));
    default = null;
    example = {
      stylish.styles."-1" = {
        name = "No underlines";
        enabled = true;
        sections = [
          {
            code = "a { text-decoration: none; }";
            domains = [ "example.org" ];
          }
        ];
      };
    };
    description = ''
      Alpha: records in the extension's IndexedDB, by database, store and key. This writes an internal
      format of Chromium, so back up the profile first and expect that a browser update stops it from
      working. It cannot change records that are not from here, stores with indexes, values over 64 KiB
      compressed, or databases in SQLite, which Chromium is moving to.

      The extension has to have run once. In a store that counts its records, such as this one of
      Stylus, new keys have to be negative numbers. One record that is refused holds back all others
      of its extension.

      Merged at every start into what is stored, and removed as a whole once it is not declared, unless
      it was changed since or the browser has no extension entry left. Values end up in the Nix store,
      which every user can read.
    '';
  };
}
