{ lib }:
let
  browsers = import ../browsers { inherit lib; };

  engine = name: lib.filterAttrs (_: browser: browser.engine == name) browsers;

  enabled = lib.filterAttrs (_: browser: browser.enable);
  chromium = cfg: enabled (lib.intersectAttrs (engine "chromium") cfg);

  hasCrx = browser: lib.any (ext: ext.crx != null) (lib.attrValues browser.extensions);

  extensionWarnings =
    { cfg, isDarwin }:
    lib.concatLists (
      lib.mapAttrsToList (
        id: browser:
        let
          those = f: lib.concatStringsSep ", " (lib.attrNames (lib.filterAttrs (_: f) browser.extensions));
          missing = those (ext: ext.crx == null);
          forced = those (ext: ext.mode == "force_installed");
        in
        lib.optional (missing != "" && !browser.webStore.enable) (
          if isDarwin then
            ''
              programs.nixium.${id}: this browser does not install extensions on macOS, so not these:
              ${missing}
            ''
          else
            ''
              programs.nixium.${id}: this browser only installs extensions that have `crx`, so not these:
              ${missing}. With `webStore.enable`, you can add them from the Chrome Web Store.
            ''
        )
        ++ lib.optional (forced != "") ''
          programs.nixium.${id}: these extensions can be disabled, because `mode` does nothing in this
          browser: ${forced}
        ''
      ) (lib.filterAttrs (id: _: !browsers.${id}.installsFromPolicies) (chromium cfg))
    );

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

  vivaldiWarnings =
    cfg:
    lib.optional (cfg.vivaldi.enable && cfg.vivaldi.allPolicies ? SiteSearchSettings) ''
      programs.nixium.vivaldi: Vivaldi 8.3 crashes at the start with the policy `SiteSearchSettings`.
    '';

  # Later policies go before earlier ones, but the entries of these lists add up
  mergePolicies =
    a: b:
    let
      shortcuts = map (engine: engine.shortcut or null) b.SiteSearchSettings;
      # The browser ignores all engines with the same shortcut
      others = lib.filter (engine: !lib.elem (engine.shortcut or null) shortcuts) a.SiteSearchSettings;
      merged = {
        ManagedBookmarks = lib.unique (a.ManagedBookmarks ++ b.ManagedBookmarks);
        ManagedFavorites = lib.unique (a.ManagedFavorites ++ b.ManagedFavorites);
        SiteSearchSettings = others ++ b.SiteSearchSettings;
      };
      withoutDefault = lib.filterAttrs (name: _: !lib.hasPrefix "DefaultSearchProvider" name) a;
    in
    lib.recursiveUpdate (if b ? DefaultSearchProviderSearchURL then withoutDefault else a) b
    // lib.intersectAttrs (lib.intersectAttrs a b) merged;

  userConfigs =
    config:
    map (user: user.programs.nixium or { }) (
      lib.attrValues (config.home-manager.users or { })
      ++ lib.filter (user: user.enable) (lib.attrValues (config.hjem.users or { }))
    );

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

  # Browsers with the same directory read the policies of each other
  readsFrom =
    policies: id:
    lib.any (other: browsers.${other}.policyDir == browsers.${id}.policyDir) (lib.attrNames policies);

  # Its parts would mix with those of a default engine that `policies` sets
  recommended =
    config:
    let
      fixed = lib.filterAttrs (_: policies: policies ? DefaultSearchProviderSearchURL) (
        machine config (browser: browser.allPolicies)
      );
    in
    lib.filterAttrs (id: _: !readsFrom fixed id) (
      machine config (browser: browser.recommendedPolicies or { })
    );

  searchResets =
    config:
    lib.mapAttrs (id: _: { resetsSearch = readsFrom (recommended config) id; }) (engine "chromium");
in
{
  inherit
    browsers
    chromium
    enabled
    extensionWarnings
    machine
    policyFileWarnings
    recommended
    searchResets
    vivaldiWarnings
    ;

  packages =
    cfg:
    lib.filter (p: p != null) (
      lib.mapAttrsToList (_: browser: browser.finalPackage) (enabled (lib.intersectAttrs browsers cfg))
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
        ++ lib.attrNames browser.recommendedPolicies or { }
        ++ lib.optional (browser.managedStorage != { }) "the settings of extensions"
        ++ lib.optional (hasCrx browser && browsers.${id}.installsFromPolicies) "the `crx` of extensions";
      dir = id: if isDarwin then browsers.${id}.darwinDir else browsers.${id}.linuxDir;
    in
    {
      warnings =
        extensionWarnings { inherit cfg isDarwin; }
        ++ vivaldiWarnings cfg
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

      searchResets = lib.mkIf (managed && !isDarwin) (searchResets osConfig);

      extensionFiles = lib.optionalAttrs (!managed) (
        lib.concatMapAttrs (
          id: browser:
          lib.optionalAttrs (hasFiles id && browsers.${id}.installsFromPolicies) (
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
