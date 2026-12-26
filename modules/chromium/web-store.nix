{
  config,
  lib,
  sources,
  ...
}:
let
  source = sources.chromium-web-store;
  withCrx = lib.filterAttrs (_: ext: ext.crx != null) config.extensions;
in
{
  options.webStore.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = ''
      Whether to install [Chromium Web Store](https://github.com/NeverDecaf/chromium-web-store), with
      which you can add extensions from the pages of the Chrome Web Store. Updates of these appear on
      its button. The browser asks before it installs each of them.

      For this, it asks Google every hour about the extensions from there, by ID, and the update
      servers of other extensions about those. It can also turn off and remove every extension. Any
      other website can then offer you an extension too.
    '';
  };

  config = lib.mkIf config.webStore.enable {
    flags = [ "--extension-mime-request-handling=always-prompt-for-install" ];
    extensions.ocaahdebbfolfmndjeplogmgcagdmblk = {
      crx = "${source}/Chromium Web Store.crx";
      pinned = lib.mkDefault true;
      # It offers no updates for these
      storage.sync = lib.mapAttrs (_: _: true) withCrx;
    };
  };
}
