{
  formats,
  lib,
  pkgs,
  sources,
  testers,
}:
let
  json = formats.json { };
  id = "eimadpbcbfnmbkopoojfekhnkhdbieeh"; # Dark Reader

  evaluate = evaluateWith [ ];
  evaluateWith =
    modules: settings:
    lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [
        (import ../../modules/common sources)
        { programs.nixium.extensionDefinitions = [ ./definitions/example.nix ]; }
        { programs.nixium = settings; }
      ]
      ++ modules;
    };
  extensionsOf =
    browser: extensions:
    lib.mapAttrs (_: entry: removeAttrs entry [ "updateUrl" ])
      (evaluate { ${browser} = { inherit extensions; }; }).config.programs.nixium.${browser}.extensions;

  written =
    modules: browser: extensions:
    lib.foldl' lib.recursiveUpdate { } (
      lib.mapAttrsToList
        (_: entry: {
          inherit (entry) settings;
          storage = lib.filterAttrs (_: values: values != null) entry.storage;
        })
        (evaluateWith modules {
          ${browser}.extensions = lib.mapAttrs (_: settings: {
            enable = true;
            inherit settings;
          }) extensions;
        }).config.programs.nixium.${browser}.extensions
    );
  onTwitch =
    modules: browser:
    (evaluateWith modules {
      ${browser} = {
        extensions.betterttv = {
          enable = true;
          settings = {
            splitChat = true;
            sidebar = {
              auto-expand-channels = true;
              stories = false;
            };
          };
        };
        websites."https://www.twitch.tv".localStorage.bttv_settings.anonChat = true;
      };
    }).config.programs.nixium.${browser}.websites."https://www.twitch.tv".localStorage;
  twitch.bttv_settings = {
    anonChat = true;
    splitChat = true;
    # The default with 16 (`auto-expand-channels`) and without 128 (`stories`), and these two
    sidebar = [
      1914
      144
    ];
  };
  oneOfEach = {
    auto-tab-discard.period = 1200;
    keepassxc-browser.passkeys = true;
    vimium.hideHud = true;
  };

  storagesOfProfile =
    extensions:
    lib.mapAttrs (_: entry: lib.filterAttrs (_: values: values != null) entry.storage)
      (evaluate { helium.profileSettings.Work = { inherit extensions; }; })
      .config.programs.nixium.helium.profileSettings.Work.extensions;

  fails = value: !(builtins.tryEval (builtins.toJSON value)).success;
  storages = {
    settings.period = 1200;
    storage = {
      local.settings.passkeys = true;
      sync = {
        hideHud = true;
        settingsVersion = "2.4.2";
      };
    };
  };
  darkReader = settings: {
    enable = true;
    inherit settings;
  };

  read = import ../../modules/common/read-definition.nix { inherit lib; };
  definitions = map read (
    lib.filter (lib.hasSuffix ".nix") (lib.filesystem.listFilesRecursive ../../extensions)
  );

  suboptions = option: option.type.getSubOptions [ ];
  documentation =
    browser:
    lib.mapAttrsToList (_: option: lib.optionAttrSetToDocList (suboptions option)) (
      lib.filterAttrs (_: lib.isOption) (
        suboptions (suboptions (evaluate { }).options.programs.nixium.${browser}).extensions
      )
    );
in
testers.testEqualContents {
  assertion = "An extension by name adds to the entry of its ID";
  expected = json.generate "expected.json" {
    merged.${id} = {
      crx = null;
      mode = "force_installed";
      pinned = true;
      settings = { };
      storage = {
        local.syncSettings = true;
        sync.theme = {
          brightness = 80;
          contrast = 90;
        };
      };
    };
    installed.${id} = {
      crx = null;
      mode = "normal_installed";
      pinned = false;
      settings = { };
      storage = {
        local = null;
        sync = null;
      };
    };
    defined."example@example.org" = {
      mode = "normal_installed";
      pinned = false;
      settings.settings.level = 3;
      storage = {
        local = null;
        sync = null;
      };
      xpi = null;
    };
    disabled = { };
    indexed.khncfooichmfjbepaaaebmommgaepoid = {
      crx = null;
      mode = "normal_installed";
      pinned = true;
      settings = { };
      storage = {
        local = {
          on = true;
          token._secret = "/run/token";
        };
        sync = null;
      };
    };
    inProfile = {
      ${id}.sync.enabled = false;
      khncfooichmfjbepaaaebmommgaepoid.local.token._secret = "/run/token";
    };
    websites = {
      firefox = twitch;
      unsafe = twitch;
    };
    withoutSettings.fadndhdgpmmaapbmfcknlfgcflmmmieb.local.token._secret = "/run/token";
    written = {
      firefox = storages;
      helium = storages;
      unsafe = {
        settings = { };
        storage.indexedDB.FFZ.settings."p:0:chat.font-size".v = 15;
      };
    };
    fails = {
      conflict = true;
      conflictOfSettings = true;
      missingPart = true;
      notAvailable = true;
      sameTwice = true;
      sameTwiceInProfile = true;
      unknownName = true;
      unknownNameInProfile = true;
      unknownSetting = true;
      wrongValue = true;
    };
  };
  actual = json.generate "actual.json" {
    merged = extensionsOf "helium" {
      dark-reader = darkReader { theme.brightness = 80; } // {
        pinned = true;
      };
      ${id} = {
        mode = "force_installed";
        storage.sync.theme.contrast = 90;
      };
    };
    installed = extensionsOf "helium" { dark-reader.enable = true; };
    defined = extensionsOf "firefox" {
      example = {
        enable = true;
        settings.level = 3;
      };
    };
    indexed = extensionsOf "helium" {
      unhook = {
        enable = true;
        pinned = true;
        storage.local = {
          on = true;
          token._secret = "/run/token";
        };
      };
    };
    disabled = lib.deepSeq [
      definitions
      (documentation "helium")
      (documentation "firefox")
    ] (extensionsOf "helium" { dark-reader.settings.theme.brightness = 80; });
    inProfile = storagesOfProfile {
      dark-reader.storage.sync.enabled = false;
      unhook.storage.local.token._secret = "/run/token";
    };
    withoutSettings =
      lib.mapAttrs (_: entry: lib.filterAttrs (_: values: values != null) entry.storage)
        (
          extensionsOf "helium" {
            frankerfacez = {
              enable = true;
              storage.local.token._secret = "/run/token";
            };
          }
        );
    websites = {
      firefox = onTwitch [ ] "firefox";
      unsafe = onTwitch [ ../../modules/chromium/unsafe.nix ] "helium";
    };
    written = {
      firefox = written [ ] "firefox" oneOfEach;
      helium = written [ ] "helium" oneOfEach;
      unsafe = written [ ../../modules/chromium/unsafe.nix ] "helium" {
        frankerfacez."chat.font-size" = 15;
      };
    };
    fails = {
      sameTwiceInProfile = fails (storagesOfProfile {
        dark-reader = { };
        ${id} = { };
      });
      unknownNameInProfile = fails (storagesOfProfile {
        dark-raeder = { };
      });
    }
    // lib.mapAttrs (_: extensions: fails (extensionsOf "helium" extensions)) {
      conflict = {
        dark-reader.enable = true;
        dark-reader.pinned = true;
        ${id}.pinned = false;
      };
      conflictOfSettings = {
        dark-reader = darkReader { theme.brightness = 80; };
        ${id}.storage.sync.theme.brightness = 90;
      };
      missingPart.dark-reader = darkReader { automation.mode = "system"; };
      notAvailable.ublock-origin.enable = true;
      sameTwice = {
        khncfooichmfjbepaaaebmommgaepoid = { };
        unhook.enable = true;
      };
      unknownName.dark-raeder = { };
      unknownSetting.dark-reader = darkReader { brightness = 80; };
      wrongValue.dark-reader = darkReader { theme.mode = "blue"; };
    };
  };
}
