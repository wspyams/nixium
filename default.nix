let
  inherit (builtins.fromJSON (builtins.readFile ./flake.lock)) nodes;
  fetch =
    name:
    let
      inherit (nodes.${name}) locked;
    in
    fetchTarball {
      url = "https://github.com/${locked.owner}/${locked.repo}/archive/${locked.rev}.tar.gz";
      sha256 = locked.narHash;
    };
  sources = {
    helium = fetch "helium";
    browser-previews = fetch "browser-previews";
    firefox-nightly = fetch "firefox-nightly";
    zen-browser = fetch "zen-browser";
    floorp = fetch "floorp";
    chromium-web-store = fetch "chromium-web-store";
  };
in
import ./modules sources // { inherit sources; }
