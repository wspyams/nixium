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
  directory =
    if isDarwin then
      "${config.home.homeDirectory}/Library/Application Support"
    else
      config.xdg.configHome;
in
{
  home.packages = nixium.packages cfg;
  home.file = lib.mapAttrs' (path: lib.nameValuePair "${directory}/${path}") user.extensionFiles;
  home.activation = lib.mkIf isDarwin (
    lib.mapAttrs' (
      id: browser:
      lib.nameValuePair "nixium-${id}" (
        lib.hm.dag.entryAfter [ "writeBoundary" ] "run ${lib.getExe browser.apply} || true"
      )
    ) (nixium.chromium cfg)
  );
  assertions = lib.mkIf isDarwin (nixium.darwinAssertions cfg);
  programs.nixium = user.searchResets;
  inherit (user) warnings;
}
