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
  json = pkgs.formats.json { };

  declared = lib.filterAttrs (_: value: value != null);
  policies = removeAttrs (declared config.policies) (lib.attrNames specs.aliases);

  preferencesOf =
    settings:
    let
      preferences = declared settings.preferences // settings.extraPreferences;
      show = preferences."bookmark_bar.show_on_all_tabs" or null;
    in
    # When `show` is on, Chromium copies it here once and then only follows this
    lib.optionalAttrs (show != null && specs.preferences ? "bookmark_bar.visibility_state") {
      "bookmark_bar.visibility_state" = if show then 0 else 1;
    }
    // preferences;
  preferences =
    lib.genAttrs config.profiles (_: preferencesOf config)
    // lib.mapAttrs (_: profile: preferencesOf config // preferencesOf profile) config.profileSettings;

  inherit (import ./containers.nix { inherit lib specs; }) prefix toStored;
  containersOf = settings: settings.containers or { };
  containers =
    lib.mapAttrs
      (
        profile: containers:
        lib.throwIf (preferences.${profile} ? "${prefix}.containers.list")
          "programs.nixium.${id}: `containers` and the preference `${prefix}.containers.list` exclude each other."
          (toStored containers)
      )
      (
        lib.filterAttrs (_: containers: containers != { }) (
          lib.genAttrs config.profiles (_: containersOf config)
          // lib.mapAttrs (_: profile: containersOf config // containersOf profile) config.profileSettings
        )
      );

  storageOf = lib.mapAttrs (_: ext: declared ext.storage);
  storage =
    lib.genAttrs config.profiles (_: storageOf config.extensions)
    // lib.mapAttrs (
      _: profile: lib.recursiveUpdate (storageOf config.extensions) (storageOf profile.extensions)
    ) config.profileSettings;
  databasesIn =
    paths:
    lib.concatMapAttrs (
      profile:
      lib.concatMapAttrs (
        extension: areas:
        lib.mapAttrs' (area: lib.nameValuePair "${profile}/${paths.${area} extension}") (
          lib.intersectAttrs paths areas
        )
      )
    ) storage;
  databases = databasesIn {
    local = extension: "Local Extension Settings/${extension}";
    sync = extension: "Sync Extension Settings/${extension}";
  };
  # Only the unsafe modules have this option. With them, the tool also runs for what is gone
  hasIndexedDB = lib.any (lib.any (areas: areas ? indexedDB)) (
    map (profile: map (ext: ext.storage) (lib.attrValues profile.extensions)) (
      [ config ] ++ lib.attrValues config.profileSettings
    )
  );
  indexedDB = databasesIn {
    indexedDB = extension: "IndexedDB/chrome-extension_${extension}_0.indexeddb.leveldb";
  };

  sitesOf = settings: lib.attrValues settings.websites;
  byOrigin =
    area: lib.foldl' (all: site: lib.recursiveUpdate all { ${site.origin} = site.${area}; }) { };
  forWebsites =
    path: valuesOf:
    lib.filterAttrs (_: values: values != { }) (
      lib.mapAttrs' (profile: lib.nameValuePair "${profile}/${path}") (
        lib.genAttrs config.profiles (_: valuesOf (sitesOf config))
        // lib.mapAttrs (_: profile: valuesOf (sitesOf config ++ sitesOf profile)) config.profileSettings
      )
    );
  parseOrigin = (import ../common/origin.nix { inherit lib; }).parse;
  directoryOf =
    website:
    let
      origin = parseOrigin website;
      port = if origin.hasPort then toString origin.port else "0";
    in
    "${origin.scheme}_${lib.replaceStrings [ ":" ] [ "_" ] origin.host}_${port}.indexeddb.leveldb";
  indexedDBOfWebsites =
    lib.concatMapAttrs
      (directory: lib.mapAttrs' (website: lib.nameValuePair "${directory}/${directoryOf website}"))
      (
        forWebsites "IndexedDB" (
          sites: lib.filterAttrs (_: databases: databases != { }) (byOrigin "indexedDB" sites)
        )
      );
  localStorage = forWebsites "Local Storage/leveldb" (byOrigin "localStorage");
  toStoredCookies = (import ../common/website-cookies.nix { inherit lib; }).toStored;
  cookies =
    let
      stored = forWebsites "Cookies" (
        sites: lib.mergeAttrsList (map (site: toStoredCookies site.origin site.cookies) sites)
      );
    in
    lib.throwIf (id == "microsoft-edge" && stored != { })
      "programs.nixium.${id}: Edge keeps cookies in a format of its own, so `websites.<origin>.cookies` does not work with it."
      stored;

  applyWith =
    name: databases:
    "storage=${json.generate "nixium-${id}-${name}.json" databases}\n"
    + lib.replaceStrings [ "nixium-storage" ] [ "nixium-${name}" ] (lib.readFile ../scripts/storage.sh);

  extensionSettings =
    policies.ExtensionSettings or { }
    // lib.mapAttrs (
      extension: ext:
      {
        installation_mode = ext.mode;
        update_url = ext.updateUrl;
        toolbar_pin = if ext.pinned then "force_pinned" else "default_unpinned";
      }
      // lib.optionalAttrs (ext.crx != null) {
        update_url = "file://${pin extension ext.crx}/updates.xml";
        # Without this, the package updates from the URL in its own manifest
        override_update_url = true;
      }
    ) (lib.optionalAttrs browser.installsFromPolicies config.extensions);

  pin =
    extension: crx:
    pkgs.runCommand "${extension}-pin"
      {
        nativeBuildInputs = [
          pkgs.jq
          pkgs.libarchive
        ];
      }
      ''
        mkdir "$out"
        # A store path can have characters that mean something else in a URL
        ln -s ${lib.escapeShellArg "${crx}"} "$out/extension.crx"
        version=$(bsdtar -xOf "$out/extension.crx" manifest.json | jq -r .version)
        cat > "$out/updates.xml" <<EOF
        <gupdate xmlns="http://www.google.com/update2/response" protocol="2.0">
          <app appid="${extension}">
            <updatecheck codebase="file://$out/extension.crx" version="$version"/>
          </app>
        </gupdate>
        EOF
      '';

  packages = pkgs.runCommand "nixium-${id}-packages.json" { nativeBuildInputs = [ pkgs.jq ]; } ''
    {
      echo '{}'
    ${lib.concatStrings (
      lib.mapAttrsToList (extension: ext: ''
        sed -nE 's|.*codebase="file://(.*)" version="(.*)".*|{"${extension}":{"external_crx":"\1","external_version":"\2"}}|p' \
          ${pin extension ext.crx}/updates.xml
      '') (lib.filterAttrs (_: ext: ext.crx != null) config.extensions)
    )}
    } | jq --slurp add > "$out"
  '';
  idsOf = extensions: lib.escapeShellArg (builtins.toJSON (lib.attrNames extensions));

  desired = json.generate "nixium-${id}.json" (
    {
      "Local State" = declared config.localState // config.extraLocalState;
    }
    // lib.mapAttrs' (profile: lib.nameValuePair "${profile}/Preferences") preferences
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
    lib.attrNames (lib.mergeAttrsList (lib.attrValues preferences))
  );

  apply = pkgs.writeShellApplication {
    name = "nixium-apply-${id}";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
    ]
    ++ lib.optional (databases != { }) (pkgs.callPackage ./storage/package.nix { })
    ++ lib.optional hasIndexedDB (pkgs.callPackage ./storage/package.nix { name = "indexeddb"; })
    ++ lib.optionals (config ? websites) (
      map (name: pkgs.callPackage ./storage/package.nix { inherit name; }) [
        "cookies"
        "localstorage"
      ]
    );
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
    # First, because the browser starts even when the rest fails
    + lib.optionalString (!browser.installsFromPolicies) (
      ''
        packages=${packages}
        declared=${idsOf config.extensions}
        pinned=${idsOf (lib.filterAttrs (_: ext: ext.pinned) config.extensions)}
      ''
      + lib.readFile ../scripts/extensions.sh
    )
    + lib.readFile ../scripts/apply.sh
    + lib.optionalString (containers != { }) (
      ''
        prefix=${prefix}
        containers=${json.generate "nixium-${id}-containers.json" containers}
      ''
      + lib.readFile ../scripts/containers.sh
    )
    + lib.optionalString config.resetsSearch (lib.readFile ../scripts/search.sh)
    + lib.optionalString (databases != { }) (applyWith "storage" databases)
    + lib.optionalString hasIndexedDB (applyWith "indexeddb" (indexedDB // indexedDBOfWebsites))
    + lib.optionalString (config ? websites) (
      applyWith "localstorage" localStorage + applyWith "cookies" cookies
    );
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
