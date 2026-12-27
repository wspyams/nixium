{
  browser,
  catalog,
  config,
  defaultPackage,
  extensionIndex,
  id,
  lib,
  pkgs,
  specs,
  ...
}:
let
  inherit (lib) mkOption types;
  json = pkgs.formats.json { };
  inherit
    (import ../common/settings.nix {
      inherit lib;
      inherit json;
      integer = types.ints.s32;
    })
    mkSettings
    ;

  storage = lib.modules.importApply ../common/storage.nix {
    note = ''
      The browser reads the files of secrets itself, so a sandbox around it has to show them.

      Values are also merged when the extension is enabled or updated. When an update is installed at
      a start, they follow at the next one.

      With this, configuration files of the browser such as `librewolf.overrides.cfg` run with full
      access to it.
    '';
  };

  websites = lib.modules.importApply ../common/websites.nix {
    cookies = "The browser reads the files of secrets itself, so a sandbox around it has to show them.";
    indexedDB = "The browser itself makes the changes. What takes it more than ten seconds follows while it runs.";
    description = ''
      Data that websites keep in the browser. Values are readable by every user of the machine, in the
      Nix store, so never put passwords or tokens here: only `cookies` can take them from a file.
      Containers, private windows and other partitions, such as a website inside of another, do not
      have them.

      Set at every start, and removed once they are not declared, unless they were changed since. What
      they replaced does not come back by itself. A key that the website already has is only changed
      if both are JSON objects. If this is the last website that the browser declares, `{ }` for it
      removes what was set.

      Where the browser clears this data when it exits, as LibreWolf does, changes that you or the
      website make are gone at the next start. After a crash it only does so while it starts, and then
      the first page can miss the values.

      The first start after a visit to such a website takes about 60 ms longer for each.

      With this, configuration files of the browser such as `librewolf.overrides.cfg` run with full
      access to it.
    '';
  };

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
      "localStorage"
      "managed"
      "sync"
    ];
    extension = ./extension.nix;
    byId = [ storage ];
  };

  preferenceOptions = {
    preferences = mkSettings specs.preferences ''
      Settings of a profile. They can be changed in the browser, until it starts again. A policy that
      locks a preference goes before it, see `about:policies`.
    '';
    extraPreferences = mkOption {
      type = types.attrsOf (
        types.oneOf [
          types.bool
          types.ints.s32
          types.str
        ]
      );
      default = { };
      description = ''
        Preferences without an option in `preferences`. `about:config` lists them all. A policy that
        locks a preference goes before it, see `about:policies`.
      '';
    };
  };

  profile = {
    imports = [
      websites
      (import ./containers.nix { inherit id lib; })
      ./css.nix
      (lib.modules.importApply ./features.nix { inherit specs; })
      (lib.modules.importApply ./shortcuts.nix {
        inherit id;
        specs = {
          inherit (specs) preferences;
          policies = { };
          aliases = { };
        };
      })
    ]
    ++ lib.optional (id == "zen") (
      lib.modules.importApply ./zen.nix {
        inherit specs;
        inherit (config) containers;
      }
    )
    ++ lib.optional (id == "floorp") ./workspaces.nix;
    options = preferenceOptions // {
      extensions = mkOption (
        extensionOptions.profile
        // {
          description = ''
            Storage of extensions in this profile, by name or ID. It goes before that of all profiles. An entry
            does not install the extension.
          '';
        }
      );
    };
    config._module.args = { inherit pkgs; };
  };
in
{
  imports = [ websites ];

  options = preferenceOptions // {
    package = mkOption {
      type = types.package;
      default = defaultPackage;
      defaultText = lib.literalMD "the package of ${browser.name}";
      description = "The package, which has to come from `wrapFirefox` of nixpkgs.";
    };

    finalPackage = mkOption {
      type = types.package;
      readOnly = true;
      description = "The package with its policies and preferences.";
    };

    profileSettings = mkOption {
      type = types.attrsOf (types.submodule profile);
      # A manual would list the preferences twice
      visible = "shallow";
      default = { };
      example = {
        work.startup = "home";
      };
      description = ''
        Preferences of single profiles, by their name in `about:profiles`. They go before those of
        all profiles, but a policy that locks a preference goes before both, see `about:policies`.
        Those of Firefox Suggest, `quicksuggest`, can have no effect here.

        With this, configuration files of the browser such as `librewolf.overrides.cfg` run with full
        access to it.
      '';
    };

    # Inside the type, where `policies = lib.mkDefault { … }` does not lose to it
    policies = mkOption {
      type = types.submodule {
        config.ShowHomeButton = lib.mkIf (config.homeButton != null) config.homeButton;
      };
    };

    homeButton = mkOption {
      type = types.nullOr types.bool;
      default = null;
      description = ''
        Whether to show the home button. It can be changed in the browser, until it starts again,
        and stays as it is when you remove this.
      '';
    };

    extensions = mkOption (
      extensionOptions.all
      // {
        description = "Extensions to install in every profile, by name or ID.";
      }
    );

    presetPolicies = mkOption {
      type = types.submodule { freeformType = json.type; };
      default = { };
      internal = true;
      description = "Policies of the presets.";
    };
  };

  config.websites = lib.mkMerge (map (ext: ext.websites or { }) (lib.attrValues config.extensions));
}
