# Adds to the options that are there, so it also works next to the normal module
{ lib, ... }:
let
  inherit (lib) mkOption types;
  inherit (import ../common/values.nix { inherit lib; }) value;

  chromium = lib.filterAttrs (_: browser: browser.engine == "chromium") (
    import ../../browsers { inherit lib; }
  );

  websites = lib.modules.importApply ../common/websites.nix {
    description = ''
      Alpha: data that websites keep in the browser. All websites share one database, and this writes
      its internal format, so a mistake can log you out of every website. Back up the profile first,
      and expect that a browser update stops this from working.

      The launcher keeps a browser from starting while this runs. Do not start one in another way then,
      and none during an activation on macOS: it could delete this data of all websites.

      Values are readable by every user of the machine, in the Nix store, so never put passwords or
      tokens here. Private windows and other partitions, such as a website inside of another, do not
      have them.

      Set at every start, and removed once they are not declared, unless they were changed since. What
      they replaced does not come back by itself. A key that the website already has is only changed
      if both are JSON objects. One value that is refused holds back all others of the profile.
    '';
  };
  extensions.options.extensions = mkOption {
    type = types.attrsOf (types.submodule { options.storage = { inherit indexedDB; }; });
  };
  indexedDB = mkOption {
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
in
{
  options.programs.nixium = lib.mapAttrs (
    _: _:
    mkOption {
      type = types.submodule {
        imports = [
          extensions
          websites
        ];
        options.profileSettings = mkOption {
          type = types.attrsOf (
            types.submodule {
              imports = [
                extensions
                websites
              ];
            }
          );
        };
      };
    }
  ) chromium;
}
