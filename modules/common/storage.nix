{
  json,
  note ? "",
}:
{ lib, ... }:
let
  mkStorage =
    description:
    lib.mkOption {
      type = lib.types.nullOr (lib.types.attrsOf json.type);
      default = null;
      example.theme.brightness = 80;
      description = ''
        ${description} Merged at every start into what the extension has stored. Values end up in the
        Nix store, which every user can read. If this is the last storage that the browser declares,
        `{ }` removes what was set and `null` leaves it. Values that were changed since then stay.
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
