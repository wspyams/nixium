# Origins of websites as browsers write them, so without the default port. This leaves out some that are
# rare: names whose last part starts with a digit, and most addresses of IPv6
{ lib }:
let
  address = "([0-9]{1,3}\\.){3}[0-9]{1,3}|\\[::1]";
  match = lib.match "(https?)://(([a-z0-9_-]+\\.)*[a-z_][a-z0-9_-]*|${address})(:([1-9][0-9]{0,4}))?";
  defaults = {
    http = 80;
    https = 443;
  };
in
rec {
  parse =
    text:
    let
      parts = match text;
      scheme = lib.head parts;
      port = lib.last parts;
    in
    {
      inherit scheme;
      host = lib.elemAt parts 1;
      port = if port == null then defaults.${scheme} else lib.toInt port;
      hasPort = port != null;
      isAddress = lib.match address (lib.elemAt parts 1) != null;
    };
  type =
    lib.types.addCheck lib.types.str (
      text:
      match text != null
      && (
        let
          origin = parse text;
        in
        !origin.hasPort || (origin.port <= 65535 && origin.port != defaults.${origin.scheme})
      )
    )
    // {
      description = "origin of a website, such as `https://example.org`, without a path";
    };
}
