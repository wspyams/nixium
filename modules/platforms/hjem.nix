{
  config,
  lib,
  pkgs,
  ...
}@args:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
  nixium = import ../lib.nix { inherit lib; };
  cfg = config.programs.nixium;
  user = nixium.user {
    inherit cfg isDarwin;
    osConfig = args.osConfig or null;
  };
in
{
  packages = nixium.packages cfg;
  files = lib.mkIf isDarwin (
    lib.mapAttrs' (path: lib.nameValuePair "Library/Application Support/${path}") user.extensionFiles
  );
  xdg.config.files = lib.mkIf (!isDarwin) user.extensionFiles;
  assertions = lib.mkIf isDarwin (nixium.trackedAssertions cfg);
  inherit (user) warnings;
}
