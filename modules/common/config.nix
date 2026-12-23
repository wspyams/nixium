{
  browser,
  config,
  id,
  lib,
  pkgs,
  specs,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;

  declared = lib.filterAttrs (_: value: value != null);
  policies = removeAttrs (declared config.policies) (lib.attrNames specs.aliases);
  preferences = declared config.preferences // config.extraPreferences;

  extensionSettings =
    policies.ExtensionSettings or { }
    // lib.mapAttrs (_: ext: {
      installation_mode = ext.mode;
      update_url = ext.updateUrl;
      toolbar_pin = if ext.pinned then "force_pinned" else "default_unpinned";
    }) config.extensions;

  desired = (pkgs.formats.json { }).generate "nixium-${id}.json" (
    {
      "Local State" = declared config.localState // config.extraLocalState;
    }
    // lib.genAttrs' config.profiles (profile: lib.nameValuePair "${profile}/Preferences" preferences)
  );

  package =
    if config.package == null || config.flags == [ ] then
      config.package
    else
      config.package.override {
        # nixpkgs takes one string, the package of Helium a list
        ${browser.flagsArgument} =
          if browser.flagsArgument == "flags" then config.flags else lib.concatStringsSep " " config.flags;
      };
in
{
  allPolicies =
    policies
    // lib.optionalAttrs (extensionSettings != { }) { ExtensionSettings = extensionSettings; }
    // config.extraPolicies;

  managedStorage = lib.filterAttrs (_: settings: settings != { }) (
    lib.mapAttrs (_: ext: ext.settings) config.extensions // config.extensionSettings
  );

  trackedPreferences = lib.intersectLists (lib.importJSON ../../data/tracked.json).preferences (
    lib.attrNames preferences
  );

  apply = pkgs.writeShellApplication {
    name = "nixium-apply-${id}";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
    ];
    text = ''
      desired=${desired}
      dir=${
        if isDarwin then
          ''"$HOME/Library/Application Support"/${lib.escapeShellArg browser.darwinDir}''
        else
          ''"''${XDG_CONFIG_HOME:-$HOME/.config}"/${browser.linuxDir}''
      }
    ''
    + lib.optionalString isDarwin (lib.readFile ../scripts/darwin-running.sh)
    + lib.readFile ../scripts/apply.sh;
  };

  # A changed app bundle would lose its signature on macOS
  finalPackage =
    if package == null || isDarwin then
      package
    else
      pkgs.callPackage ./launcher.nix {
        inherit package;
        inherit (config) apply;
        inherit (browser) linuxDir;
        program = package.meta.mainProgram or id;
      };
}
