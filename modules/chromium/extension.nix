{ updateUrl }:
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
    crx = mkOption {
      type = types.nullOr types.path;
      default = null;
      example = lib.literalExpression "./extension.crx";
      description = "The signed package to install and stay at, instead of what `updateUrl` offers.";
    };
    updateUrl = mkOption {
      type = types.str;
      default = updateUrl;
      description = "Where the extension is installed and updated from.";
    };
    settings = mkOption {
      type = types.attrsOf types.anything;
      default = { };
      description = "Managed storage: policies for the extension, if it supports them. Others need `storage`.";
    };
  };
}
