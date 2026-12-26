{ lib }:
let
  browsers = import ../browsers { inherit lib; };

  engine = name: lib.filterAttrs (_: browser: browser.engine == name) browsers;

  enabled = lib.filterAttrs (_: browser: browser.enable);
  chromium = cfg: enabled (lib.intersectAttrs (engine "chromium") cfg);

  hasCrx = browser: lib.any (ext: ext.crx != null) (lib.attrValues browser.extensions);

  crxWarnings =
    cfg:
    lib.mapAttrsToList (id: _: ''
      programs.nixium.${id}: this browser does not install extensions from policies, so `crx` does
      nothing.
    '') (lib.filterAttrs (id: browser: hasCrx browser && !browsers.${id}.crx) (chromium cfg));

  # Firefox reads this file instead of the one in its package
  policyFileWarnings =
    cfg: osConfig:
    lib.concatLists (
      lib.mapAttrsToList (
        id: browser:
        let
          file = "${browsers.${id}.policyDir}/policies.json";
        in
        lib.optional (browser.allPolicies != { } && osConfig.environment.etc.${file}.enable or false) ''
          programs.nixium.${id}: the policies and extensions do nothing, because /etc/${file} replaces
          them. `programs.firefox.enable` of NixOS writes this file for Firefox.
        ''
      ) (enabled (lib.intersectAttrs (engine "firefox") cfg))
    );

  # Later policies go before earlier ones, but bookmarks add up
  mergePolicies =
    a: b:
    lib.recursiveUpdate a b
    // lib.mapAttrs (name: bookmarks: lib.unique (a.${name} ++ bookmarks)) (
      lib.intersectAttrs {
        ManagedBookmarks = null;
        ManagedFavorites = null;
      } (lib.intersectAttrs a b)
    );

  userConfigs =
    config:
    map (user: user.programs.nixium or { }) (
      lib.attrValues (config.home-manager.users or { })
      ++ lib.filter (user: user.enable) (lib.attrValues (config.hjem.users or { }))
    );
in
{
  inherit
    browsers
    chromium
    crxWarnings
    enabled
    policyFileWarnings
    ;

  packages =
    cfg:
    lib.filter (p: p != null) (lib.mapAttrsToList (_: browser: browser.finalPackage) (enabled cfg));

  machine =
    config: get:
    lib.filterAttrs (_: value: value != { }) (
      lib.mapAttrs (
        id: _:
        lib.foldl' mergePolicies { } (
          map (cfg: lib.optionalAttrs (cfg.${id}.enable or false) (get cfg.${id})) (
            [ config.programs.nixium ] ++ userConfigs config
          )
        )
      ) (engine "chromium")
    );

  darwinAssertions =
    cfg:
    lib.mapAttrsToList (id: browser: {
      assertion = browser.trackedPreferences == [ ];
      message = ''
        programs.nixium.${id}: macOS resets these preferences when anything but the browser changes
        them, use a policy instead: ${lib.concatStringsSep ", " browser.trackedPreferences}
      '';
    }) (chromium cfg)
    ++ lib.mapAttrsToList (id: browser: {
      assertion = !hasCrx browser;
      message = ''
        programs.nixium.${id}: macOS browsers block extensions from outside the Chrome Web Store, so
        `crx` does not work.
      '';
    }) (chromium cfg);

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
        ++ policyFileWarnings cfg osConfig
        ++ lib.optionals (!managed) (
          lib.concatLists (
            lib.mapAttrsToList (
              id: browser:
              lib.optional (ignored id browser != [ ]) ''
                programs.nixium.${id}: these do nothing without nixium's NixOS or nix-darwin module,
                because a user cannot set policies: ${lib.concatStringsSep ", " (ignored id browser)}
              ''
            ) (chromium cfg)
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
        ) (chromium cfg)
      );
    };
}
