# Adds to the options that are there, so it also works next to the normal module
{ lib, ... }:
let
  inherit (lib) mkOption types;

  chromium = lib.filterAttrs (_: browser: browser.engine == "chromium") (
    import ../../browsers { inherit lib; }
  );

  websites = lib.modules.importApply ../common/websites.nix {
    cookies = ''
      Alpha: this writes into the database with the cookies of all websites, in its internal format.
      It only knows the version of Chromium 159, changes nothing with another one, and does not work
      with Edge. The browser has to have run once. It keeps the value unencrypted until the website
      sets the cookie again.
    '';
    indexedDB = ''
      Alpha: this writes an internal format of Chromium. It cannot change stores with indexes, values
      over 64 KiB compressed, or databases in SQLite, which Chromium is moving to. In a store that
      counts its records, new keys have to be negative numbers. One record that is refused holds back
      all others of the website.
    '';
    description = ''
      Alpha: data that websites keep in the browser. All websites share one database, and this writes
      its internal format, so a mistake can log you out of every website. Back up the profile first,
      and expect that a browser update stops this from working.

      The launcher keeps a browser from starting while this runs. Do not start one in another way then,
      and none during an activation on macOS: it could delete this data of all websites.

      Values are readable by every user of the machine, in the Nix store, so never put passwords or
      tokens here: only `cookies` can take them from a file. Private windows, containers and other
      partitions, such as a website inside of another, do not have them.

      Set at every start, and removed once they are not declared, unless they were changed since. What
      they replaced does not come back by itself. A key that the website already has is only changed
      if both are JSON objects. One value that is refused holds back all others of the profile.
    '';
  };
in
{
  options.programs.nixium = lib.mapAttrs (
    _: _:
    mkOption {
      type = types.submodule (
        { config, ... }:
        {
          imports = [ websites ];
          options.profileSettings = mkOption { type = types.attrsOf (types.submodule websites); };
          config = {
            _module.args.unsafe = true;
            websites = lib.mkMerge (map (ext: ext.websites or { }) (lib.attrValues config.extensions));
          };
        }
      );
    }
  ) chromium;
}
