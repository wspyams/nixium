{
  browser,
  defaultPackage,
  lib,
  pkgs,
  specs,
  ...
}:
let
  inherit (lib) mkOption types;
  json = pkgs.formats.json { };
  inherit (import ./settings.nix { inherit lib json; })
    mkAliases
    mkExtra
    mkOptions
    mkSettings
    ;

  mkInternal =
    type:
    mkOption {
      inherit type;
      internal = true;
      readOnly = true;
    };

  preferenceOptions = {
    preferences = mkSettings specs.preferences ''
      Settings of a profile. They can be changed in the browser, until they are applied again.
    '';
    extraPreferences = mkExtra ''
      Preferences without an option in `preferences`. `chrome://prefs-internals` lists them all.
    '';
  };

  profile = {
    imports = [
      (lib.modules.importApply ./shortcuts.nix {
        specs = {
          inherit (specs) preferences;
          policies = { };
          localState = { };
          aliases = { };
        };
      })
    ];
    options = preferenceOptions;
    config._module.args = { inherit pkgs; };
  };
in
{
  options = preferenceOptions // {
    enable = lib.mkEnableOption browser.name;

    package = mkOption {
      type = types.nullOr types.package;
      default = defaultPackage;
      defaultText = lib.literalMD "the package of ${browser.name}, or `null` where there is none";
      description = "The package, or `null` to only manage the settings.";
    };

    finalPackage = mkOption {
      type = types.nullOr types.package;
      readOnly = true;
      description = "The package with its flags and, on Linux, a launcher that applies the preferences.";
    };

    flags = mkOption {
      type = types.listOf types.str;
      default = [ ];
      example = [ "--ozone-platform-hint=auto" ];
      description = "Command line flags. Chromium only uses the last `--enable-features`.";
    };

    profiles = mkOption {
      type = types.listOf types.str;
      default = [ "Default" ];
      example = [
        "Default"
        "Profile 1"
      ];
      description = "Profile directories that get the preferences.";
    };
    profileSettings = mkOption {
      type = types.attrsOf (types.submodule profile);
      default = { };
      example = {
        "Profile 1".doNotTrack = true;
      };
      description = ''
        Preferences of single profile directories. They go before those of all profiles. Turning on
        something that a preset turns off lifts its policy for every profile.
      '';
    };

    policies =
      mkSettings specs.policies "Policies. They apply to every profile and cannot be changed in the browser."
      // {
        type = types.submodule [
          { options = mkOptions specs.policies; }
          (mkAliases specs)
        ];
      };
    localState = mkSettings specs.localState ''
      Settings that all profiles share. They can be changed in the browser, until they are applied again.
    '';

    extraPolicies = mkExtra "Policies without an option in `policies`.";
    extraLocalState = mkExtra ''
      Shared settings without an option in `localState`, such as `browser.enabled_labs_experiments`
      for `chrome://flags`.
    '';

    extensions = mkOption {
      type = types.attrsOf (types.submodule ./extension.nix);
      default = { };
      description = "Extensions to install in every profile, by ID.";
    };
    extensionSettings = mkOption {
      type = types.attrsOf (types.attrsOf json.type);
      default = { };
      description = "Managed storage by ID, for extensions that the browser bundles.";
    };

    allPolicies = mkInternal (types.attrsOf json.type);
    managedStorage = mkInternal (types.attrsOf json.type);
    trackedPreferences = mkInternal (types.listOf types.str);
    apply = mkInternal types.package;
  };
}
