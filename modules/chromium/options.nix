{
  browser,
  catalog,
  defaultPackage,
  extensionIndex,
  lib,
  pkgs,
  specs,
  unsafe,
  ...
}:
let
  inherit (lib) mkOption types;
  json = pkgs.formats.json { };
  inherit (import ../common/settings.nix { inherit lib json; })
    mkExtra
    mkInternal
    mkSettings
    ;

  containers = import ./containers.nix { inherit lib specs; };
  storage = [
    (lib.modules.importApply ../common/storage.nix {
      note = "\nIn a profile that was copied without the times of its files, a secret stays.\n";
    })
  ]
  ++ lib.optional unsafe ./storage/indexeddb.nix;

  extensionOptions = import ../common/extensions.nix {
    inherit
      browser
      catalog
      extensionIndex
      json
      lib
      ;
    areas = [
      "local"
      "managed"
      "sync"
    ]
    ++ lib.optionals unsafe [
      "indexedDB"
      "localStorage"
    ];
    extension = lib.modules.importApply ./extension.nix { inherit (browser) updateUrl; };
    byId = storage;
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
      (lib.modules.importApply ../common/shortcuts.nix {
        shortcuts = import ./shortcuts.nix;
        specs = {
          inherit (specs) preferences;
          policies = { };
          localState = { };
          aliases = { };
        };
      })
    ]
    ++ containers.modules;
    options = preferenceOptions // {
      extensions = mkOption (
        extensionOptions.profile
        // {
          description = ''
            Storage of extensions in this profile, by name or ID. It goes before that of all profiles. An entry
            does not install the extension, so this also works for those that the browser bundles.
          '';
        }
      );
    };
    config._module.args = { inherit pkgs; };
  };
in
{
  options = preferenceOptions // {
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
      # A manual would list the preferences twice
      visible = "shallow";
      default = { };
      example = {
        "Profile 1".doNotTrack = true;
      };
      description = ''
        Preferences of single profile directories. They go before those of all profiles. Turning on
        something that a preset turns off lifts its policy for every profile.
      '';
    };

    localState = mkSettings specs.localState ''
      Settings that all profiles share. They can be changed in the browser, until they are applied again.
    '';

    extraLocalState = mkExtra ''
      Shared settings without an option in `localState`, such as `browser.enabled_labs_experiments`
      for `chrome://flags`.
    '';

    extensions = mkOption (
      extensionOptions.all
      // {
        description = "Extensions to install in every profile, by name or ID.";
      }
    );
    extensionSettings = mkOption {
      type = types.attrsOf (types.attrsOf json.type);
      default = { };
      description = "Managed storage by ID, for extensions that the browser bundles.";
    };

    managedStorage = mkInternal (types.attrsOf json.type);
    trackedPreferences = mkInternal (types.listOf types.str);
    apply = mkInternal types.package;
    resetsSearch = mkOption {
      type = types.bool;
      default = false;
      internal = true;
      description = "Whether the machine recommends a default search engine to this browser.";
    };
  };
}
