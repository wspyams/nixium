{
  config,
  id,
  lib,
  pkgs,
  specs,
  ...
}:
let
  inherit (import ./ai-controls.nix { inherit lib; }) mergePolicies;

  declared = lib.filterAttrs (_: value: value != null);

  policiesOf =
    specs: values:
    declared (
      lib.mapAttrs (
        name: value:
        let
          spec = lib.findFirst (spec: spec ? options) { } ([ specs.${name} ] ++ specs.${name}.either or [ ]);
          policies = policiesOf spec.options value;
        in
        if !(spec ? options && lib.isAttrs value) then
          value
        else if policies == { } then
          null
        else
          policies
      ) values
    );

  extensionSettings = lib.mapAttrs (
    _: ext:
    {
      installation_mode = ext.mode;
      default_area = if ext.pinned then "navbar" else "menupanel";
    }
    // lib.optionalAttrs (ext.updateUrl != null) { update_url = ext.updateUrl; }
    // lib.optionalAttrs (ext.xpi != null) {
      # A store path can have characters that mean something else in a URL
      install_url = "file://${
        pkgs.linkFarm "nixium-extension" { "extension.xpi" = ext.xpi; }
      }/extension.xpi";
      updates_disabled = true;
    }
  ) config.extensions;

  managedStorage = lib.filterAttrs (_: settings: settings != { }) (
    lib.mapAttrs (_: ext: ext.settings) config.extensions
  );

  presetPolicies = policiesOf specs.policies config.presetPolicies;
  policies = [
    (policiesOf specs.policies (removeAttrs config.policies (lib.attrNames specs.aliases)))
    (lib.optionalAttrs (extensionSettings != { }) { ExtensionSettings = extensionSettings; })
    (lib.optionalAttrs (managedStorage != { }) { "3rdparty".Extensions = managedStorage; })
    config.extraPolicies
  ];

  preferencesOf =
    settings:
    lib.optionalAttrs (declared settings.css != { }) {
      "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
    }
    // declared settings.preferences
    // lib.concatMapAttrs (_: mod: declared mod.preferences) (
      lib.filterAttrs (_: mod: mod.enable != false) (zenOf settings).mods or { }
    )
    // settings.extraPreferences;
  preferences = preferencesOf config;

  # Firefox sets these for some countries after it has read the preferences, and before the policy
  suggest =
    lib.concatMapAttrs
      (policy: name: lib.optionalAttrs (preferences ? ${name}) { ${policy} = preferences.${name}; })
      {
        OnlineEnabled = "browser.urlbar.quicksuggest.online.enabled";
        SponsoredSuggestions = "browser.urlbar.suggest.quicksuggest.sponsored";
        WebSuggestions = "browser.urlbar.suggest.quicksuggest.all";
      };
  profiles = lib.mapAttrs (_: preferencesOf) config.profileSettings;

  scripted =
    settingsOf:
    let
      shared = settingsOf config;
      profiles = lib.mapAttrs (_: profile: shared // settingsOf profile) config.profileSettings;
    in
    if lib.any (settings: settings != { }) ([ shared ] ++ lib.attrValues profiles) then
      { inherit shared profiles; }
    else
      null;
  containers = scripted (settings: settings.containers);
  workspaces = scripted (
    settings: lib.optionalAttrs (id == "floorp") (lib.mapAttrs (_: declared) settings.workspaces.spaces)
  );
  css = scripted (settings: lib.mapAttrs (_: style: "${style}") (declared settings.css));

  zenOf =
    settings:
    lib.optionalAttrs (id == "zen") (declared {
      inherit (settings) keyboardShortcuts mods workspaces;
    });
  # What the scripts get: tabs belong to a workspace by its ID, which only depends on the key
  zen =
    let
      idOf =
        key:
        let
          hash = builtins.hashString "sha256" "nixium workspace ${key}";
          part = start: length: lib.substring start length hash;
        in
        "{${part 0 8}-${part 8 4}-${part 12 4}-${part 16 4}-${part 20 12}}";
      settingsOf =
        settings:
        lib.mapAttrs (
          name: values:
          {
            keyboardShortcuts = declared values;
            mods = lib.mapAttrs (
              _: mod:
              if mod.enable then
                {
                  inherit (mod) name;
                  src = "${mod.src}";
                }
              else
                null
            ) (lib.filterAttrs (_: mod: mod.enable != null) values);
            workspaces = lib.mapAttrs (key: workspace: declared workspace // { id = idOf key; }) values;
          }
          .${name}
        ) (zenOf settings);
      all = settingsOf config;
      shared = lib.mapAttrs (_: declared) all;
      profiles = lib.mapAttrs (
        _: profile:
        lib.mapAttrs (_: declared) (
          all // lib.mapAttrs (name: values: all.${name} or { } // values) (settingsOf profile)
        )
      ) config.profileSettings;
    in
    if lib.any (settings: settings != { }) ([ shared ] ++ lib.attrValues profiles) then
      { inherit shared profiles; }
    else
      null;

  storageOf = lib.mapAttrs (_: ext: declared ext.storage);
  storage = rec {
    shared = storageOf config.extensions;
    profiles = lib.mapAttrs (
      _: profile: lib.recursiveUpdate shared (storageOf profile.extensions)
    ) config.profileSettings;
  };
  hasStorage = lib.any (ext: ext != { }) (
    lib.concatMap lib.attrValues ([ storage.shared ] ++ lib.attrValues storage.profiles)
  );

  inherit (import ../common/website-cookies.nix { inherit lib; }) toStored;
  websitesOf = settings: {
    localStorage = lib.mapAttrs' (
      _: site: lib.nameValuePair site.origin site.localStorage
    ) settings.websites;
    indexedDB = lib.filterAttrs (_: databases: databases != { }) (
      lib.mapAttrs' (_: site: lib.nameValuePair site.origin site.indexedDB) settings.websites
    );
    cookies = lib.concatMapAttrs (_: site: toStored site.origin site.cookies) settings.websites;
  };
  websites = rec {
    shared = websitesOf config;
    profiles = lib.mapAttrs (
      _: profile:
      let
        own = websitesOf profile;
      in
      {
        localStorage = lib.recursiveUpdate shared.localStorage own.localStorage;
        indexedDB = lib.recursiveUpdate shared.indexedDB own.indexedDB;
        cookies = shared.cookies // own.cookies;
      }
    ) config.profileSettings;
  };
  hasWebsites = lib.any (settings: settings.websites != { }) (
    [ config ] ++ lib.attrValues config.profileSettings
  );

  # The browser needs all of these settings, but it has none before its first start
  defaultsOf =
    spec:
    if spec ? options then
      declared (lib.mapAttrs (_: defaultsOf) spec.options)
    else
      spec.default or null;
  features = rec {
    shared = config.features;
    profiles = lib.mapAttrs (
      _: profile: lib.recursiveUpdate shared profile.features
    ) config.profileSettings;
    defaults = lib.mapAttrs (
      _: feature:
      defaultsOf feature // lib.optionalAttrs (feature ? version) { schemaVersion = feature.version; }
    ) (lib.filterAttrs (_: feature: feature ? options) specs.features);
  };
  # Always, to remove what is no longer declared
  hasFeatures = specs.features != { };

  # A bundle, because autoconfig has no imports. Its names are only visible in it
  script =
    name: declared:
    let
      json = pkgs.writeText "${name}.js" ''
        const declared = JSON.parse(${builtins.toJSON (builtins.toJSON declared)});
      '';
    in
    pkgs.runCommandLocal "nixium-${name}.js"
      {
        nativeBuildInputs = [ pkgs.esbuild ];
        passthru = { inherit name declared; };
      }
      ''
        cd ${./scripts}
        {
          echo "{"
          cat ${json}
          # Firefox ESR, the oldest version in nixpkgs
          esbuild ${name}.ts --bundle --format=iife --target=firefox153
          echo "}"
        } > "$out"
      '';
in
{
  allPolicies = mergePolicies false ([ presetPolicies ] ++ policies);

  finalPackage = config.package.override (
    old:
    let
      # An address to install from would go before the one for updates
      updated = lib.attrNames (lib.filterAttrs (_: ext: ext.updateUrl != null) config.extensions);
      withoutUpdated =
        policies:
        policies
        // lib.optionalAttrs (policies ? ExtensionSettings) {
          ExtensionSettings = lib.mapAttrs (
            id: settings: if lib.elem id updated then removeAttrs settings [ "install_url" ] else settings
          ) policies.ExtensionSettings;
        };

      all = mergePolicies (old ? extraPoliciesFiles) (
        [
          presetPolicies
          (withoutUpdated old.extraPolicies or { })
          (lib.optionalAttrs (suggest != { }) { FirefoxSuggest = suggest; })
        ]
        ++ policies
      );

      isDeclared = name: lib.any (set: set ? ${name}) ([ preferences ] ++ lib.attrValues profiles);

      # Policies run after the preferences. Those of LibreWolf that set a declared one are left out,
      # and what they set becomes a preference. Policies that you set stay
      overruled = lib.optionalAttrs (id == "librewolf") (
        lib.filterAttrs (
          path: set:
          lib.any isDeclared (lib.attrNames set) && !lib.hasAttrByPath (lib.splitString "." path) all
        ) (import ./librewolf.nix { inherit lib; })
      );
      removed =
        map (lib.splitString ".") (lib.attrNames overruled)
        ++ map (id: [
          "ExtensionSettings"
          id
          "install_url"
        ]) updated;

      # This policy writes into the profile once, which the preference clears at the next start
      visibility = "browser.toolbars.bookmarks.visibility";
      toolbar = all.DisplayBookmarksToolbar or null;
      replaced = toolbar != null && isDeclared visibility;
      shared =
        lib.mergeAttrsList (lib.attrValues overruled)
        // lib.optionalAttrs replaced {
          ${visibility} =
            if toolbar == true then
              "always"
            else if toolbar == false then
              "newtab"
            else
              toolbar;
        }
        # The policies set these once, unless what they noted then is gone
        // lib.optionalAttrs (config.search.default != null) {
          "browser.policies.runOncePerModification.setDefaultSearchEngine" = "";
        }
        // lib.optionalAttrs (config.search.privateDefault != null) (
          {
            "browser.policies.runOncePerModification.setDefaultPrivateSearchEngine" = "";
          }
          # Without these, the policy sets the default of normal windows. ESR has the last two
          // lib.genAttrs [
            "browser.search.separatePrivateDefault.enabled"
            "browser.search.separatePrivateDefault.featureGate"
            "browser.search.separatePrivateDefault"
            "browser.search.separatePrivateDefault.ui.enabled"
          ] (_: true)
        )
        // preferences;
    in
    {
      extraPolicies = removeAttrs all (lib.optional replaced "DisplayBookmarksToolbar");
      extraPrefsFiles =
        old.extraPrefsFiles or [ ]
        ++ lib.optional (lib.any (set: set != { }) ([ shared ] ++ lib.attrValues profiles)) (
          script "preferences" { inherit shared profiles; }
        )
        ++ lib.optional (containers != null) (script "containers" containers)
        ++ lib.optional (workspaces != null) (script "workspaces" workspaces)
        ++ lib.optional (css != null) (script "css" css)
        ++ lib.optional (zen != null) (script "zen" zen)
        ++ lib.optional hasFeatures (script "features" features)
        ++ lib.optional hasStorage (script "storage" storage)
        ++ lib.optional hasWebsites (script "websites" websites);
    }
    // lib.optionalAttrs (removed != [ ] && old ? extraPoliciesFiles) {
      extraPoliciesFiles = map (
        file:
        pkgs.runCommand "policies.json" { nativeBuildInputs = [ pkgs.jq ]; } ''
          jq --argjson removed ${lib.escapeShellArg (builtins.toJSON removed)} \
            '.policies |= delpaths($removed)' ${file} > "$out"
        ''
      ) old.extraPoliciesFiles;
    }
    //
      lib.optionalAttrs
        (
          profiles != { }
          || containers != null
          || css != null
          || zen != null
          || hasFeatures
          || hasStorage
          || hasWebsites
        )
        {
          # The sandbox of these files hides which profile is running, and all other code of the browser
          extraAutoConfig = old.extraAutoConfig or "" + ''
            pref("general.config.sandbox_enabled", false);
          '';
        }
  );
}
