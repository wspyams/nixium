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
        "blocked"
      ];
      default = "normal_installed";
      description = ''
        Whether the extension can be disabled in the browser (`normal_installed`) or not. An
        extension stays installed when you remove it here, `blocked` uninstalls it.
      '';
    };
    pinned = mkOption {
      type = types.bool;
      default = false;
      description = "Whether the extension's button starts in the toolbar. You can move it in the browser.";
    };
    xpi = mkOption {
      type = types.nullOr types.path;
      default = null;
      example = lib.literalExpression "./extension.xpi";
      description = ''
        The signed package to install and stay at, instead of what is offered online. An older
        version does not replace a newer one that is installed.
      '';
    };
    updateUrl = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Where the extension is installed and updated from, instead of addons.mozilla.org.";
    };
    settings = mkOption {
      type = types.attrsOf types.anything;
      default = { };
      description = "Managed storage, for extensions that support it. Others need `storage`.";
    };
  };
}
