{
  note ? "",
}:
{ lib, ... }:
let
  inherit (lib) mkOption types;

  inherit (import ./values.nix { inherit lib; }) objectWithSecrets;

  mkStorage =
    description:
    mkOption {
      type = types.nullOr objectWithSecrets;
      default = null;
      example.theme.brightness = 80;
      description = ''
        ${description} Merged at every start into what the extension has stored. If this is the last
        storage that the browser declares, `{ }` removes what was set and `null` leaves it. Values
        that were changed since then stay.

        Values end up in the Nix store, which every user can read. For a password or token, set
        `{ _secret = "/run/agenix/token"; }`, the path of a file that you can read. This does not work
        in lists. The file is read at every start, without the newline at its end. While it is missing,
        empty or not text, the stored value stays. Who can replace the file chooses the value.

        The value is then in the profile, where programs that you run can read it. Once it is not
        declared, it is removed even if it was changed, but traces can stay in the files of the
        profile. A value that the extension had before is in the backup.
      ''
      + note;
    };
in
{
  options.storage = {
    local = mkStorage "The extension's own settings, in `chrome.storage.local`.";
    sync = mkStorage ''
      The extension's own settings, in `chrome.storage.sync`. A browser that is signed in and syncs
      extensions can overwrite them, and send them to your other devices.
    '';
  };
}
