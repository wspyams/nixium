{
  note,
  sessionNote ? "",
}:
{ lib, ... }:
let
  inherit (lib) mkOption types;
  origin = import ./origin.nix { inherit lib; };

  mkWebsites =
    description:
    mkOption {
      type = types.listOf origin.type;
      default = [ ];
      example = [ "https://example.org" ];
      inherit description;
    };
in
{
  options.cookies = {
    default = mkOption {
      type = types.nullOr (
        types.enum [
          "allow"
          "block"
          "session-only"
        ]
      );
      default = null;
      description = ''
        What websites may do that are in none of the lists: keep cookies and other data, keep none, or
        keep them until the browser exits. ${note}
      '';
    };
    allow = mkWebsites ''
      Websites that may keep cookies and other data, by origin and with all their subdomains. The
      closest entry of the three lists counts.
    '';
    block = mkWebsites "Websites that may keep no cookies and other data, with all their subdomains.";
    sessionOnly = mkWebsites ''
      Websites whose cookies and other data go when the browser exits, with all their subdomains.
      ${sessionNote}
    '';
  };
}
