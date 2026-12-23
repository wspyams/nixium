{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  options = {
    mode = mkOption {
      type = types.enum [
        "normal_installed"
        "force_installed"
      ];
      default = "normal_installed";
      description = "Whether the extension can be disabled in the browser (`normal_installed`) or not.";
    };
    pinned = mkOption {
      type = types.bool;
      default = false;
      description = "Whether to keep the extension's button in the toolbar.";
    };
    updateUrl = mkOption {
      type = types.str;
      default = "https://clients2.google.com/service/update2/crx";
      description = "Where the extension is installed and updated from.";
    };
    settings = mkOption {
      type = types.attrsOf types.anything;
      default = { };
      description = "Managed storage, for extensions that support it.";
    };
  };
}
