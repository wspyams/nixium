{ lib }:
let
  browsers = import ../browsers { inherit lib; };

  enabled = lib.filterAttrs (_: browser: browser.enable);

  hasCrx = browser: lib.any (ext: ext.crx != null) (lib.attrValues browser.extensions);

  crxWarnings =
    cfg:
    lib.mapAttrsToList (id: _: ''
      programs.nixium.${id}: this browser does not install extensions from policies, so `crx` does
      nothing.
    '') (lib.filterAttrs (id: browser: hasCrx browser && !browsers.${id}.crx) (enabled cfg));

  userConfigs =
    config:
    map (user: user.programs.nixium or { }) (
      lib.attrValues (config.home-manager.users or { })
      ++ lib.filter (user: user.enable) (lib.attrValues (config.hjem.users or { }))
    );
in
{
  inherit browsers crxWarnings enabled;

  packages =
    cfg:
    lib.filter (p: p != null) (lib.mapAttrsToList (_: browser: browser.finalPackage) (enabled cfg));

  machine =
    config: get:
    lib.filterAttrs (_: value: value != { }) (
      lib.mapAttrs (
        id: _:
        lib.foldl' lib.recursiveUpdate { } (
          map (cfg: lib.optionalAttrs (cfg.${id}.enable or false) (get cfg.${id})) (
            [ config.programs.nixium ] ++ userConfigs config
          )
        )
      ) browsers
    );

  darwinAssertions =
    cfg:
    lib.mapAttrsToList (id: browser: {
      assertion = browser.trackedPreferences == [ ];
      message = ''
        programs.nixium.${id}: macOS resets these preferences when anything but the browser changes
        them, use a policy instead: ${lib.concatStringsSep ", " browser.trackedPreferences}
      '';
    }) (enabled cfg)
    ++ lib.mapAttrsToList (id: browser: {
      assertion = !hasCrx browser;
      message = ''
        programs.nixium.${id}: macOS browsers block extensions from outside the Chrome Web Store, so
        `crx` does not work.
      '';
    }) (enabled cfg);

  user =
    {
      cfg,
      osConfig,
      isDarwin,
    }:
    let
      managed = osConfig != null && osConfig ? programs.nixium;
      hasFiles = id: isDarwin || browsers.${id}.userExtensions;
      ignored =
        id: browser:
        lib.attrNames (
          removeAttrs browser.allPolicies (
            lib.optional (hasFiles id && browser.policies.ExtensionSettings == null) "ExtensionSettings"
          )
        )
        ++ lib.optional (browser.managedStorage != { }) "the settings of extensions"
        ++ lib.optional (hasCrx browser && browsers.${id}.crx) "the `crx` of extensions";
      dir = id: if isDarwin then browsers.${id}.darwinDir else browsers.${id}.linuxDir;
    in
    {
      warnings =
        crxWarnings cfg
        ++ lib.optionals (!managed) (
          lib.concatLists (
            lib.mapAttrsToList (
              id: browser:
              lib.optional (ignored id browser != [ ]) ''
                programs.nixium.${id}: these do nothing without nixium's NixOS or nix-darwin module,
                because a user cannot set policies: ${lib.concatStringsSep ", " (ignored id browser)}
              ''
            ) (enabled cfg)
          )
        );

      extensionFiles = lib.optionalAttrs (!managed) (
        lib.concatMapAttrs (
          id: browser:
          lib.optionalAttrs (hasFiles id) (
            lib.mapAttrs' (
              extension: ext:
              lib.nameValuePair "${dir id}/External Extensions/${extension}.json" {
                text = builtins.toJSON { external_update_url = ext.updateUrl; };
              }
            ) browser.extensions
          )
        ) (enabled cfg)
      );
    };
}
