{ description }:
{ lib, ... }:
let
  inherit (lib) mkOption types;
  inherit (import ./values.nix { inherit lib; }) object;

  # As browsers write it, so without the default port. This leaves out some that are rare: names whose
  # last part starts with a digit, and most addresses of IPv6
  origin =
    types.addCheck types.str (
      text:
      let
        host = "([a-z0-9_-]+\\.)*[a-z_][a-z0-9_-]*|([0-9]{1,3}\\.){3}[0-9]{1,3}|\\[::1]";
        parts = lib.match "(https?)://(${host})(:([1-9][0-9]{0,4}))?" text;
        port = lib.last parts;
      in
      parts != null
      && (
        port == null
        || (
          lib.toInt port <= 65535
          &&
            port != {
              http = "80";
              https = "443";
            }
            .${lib.head parts}
        )
      )
    )
    // {
      description = "origin of a website, such as `https://example.org`, without a path";
    };
in
{
  options.websites = mkOption {
    type = types.attrsOf (
      types.submodule (
        { name, ... }:
        {
          options = {
            origin = mkOption {
              type = origin;
              default = name;
              internal = true;
              readOnly = true;
              description = "The name of the entry.";
            };
            localStorage = mkOption {
              type = object;
              default = { };
              description = ''
                Values by key. A text is stored as it is, anything else as JSON. An object is merged
                into the one that the website has there.
              '';
            };
          };
        }
      )
    );
    default = { };
    example."https://www.twitch.tv".localStorage = {
      bttv_settings.splitChat = true;
    };
    description = ''
      ${description}
      By origin, such as `https://www.twitch.tv`: without a path, and every subdomain is another one.
    '';
  };
}
