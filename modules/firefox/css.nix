{ lib, pkgs, ... }:
let
  inherit (lib) mkOption types;

  # A comment at the start of a style sheet looks like a path
  isText = value: !lib.hasPrefix "/" value || lib.hasPrefix "/*" value;
  mkStyle =
    what: file: example:
    mkOption {
      type = types.nullOr (
        types.coercedTo (types.addCheck types.str isText) (pkgs.writeText "nixium.css") types.path
      );
      default = null;
      inherit example;
      description = ''
        Style sheet for ${what}, as a file or text. A `${file}` of your own in the profile stays and
        goes before it.

        With this, configuration files of the browser such as `librewolf.overrides.cfg` run with full
        access to it.
      '';
    };
in
{
  options.css = {
    interface = mkStyle "the interface of the browser" "userChrome.css" (
      lib.literalExpression "./interface.css"
    );
    websites = mkStyle "websites and pages of the browser" "userContent.css" ''
      @-moz-document domain("example.org") {
        body { background: black; }
      }
    '';
  };
}
