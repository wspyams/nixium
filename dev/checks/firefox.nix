{
  formats,
  lib,
  pkgs,
  runCommand,
  sources,
  testers,
  writeText,
}:
let
  json = formats.json { };
  id = "uBlock0@raymondhill.net";
  xpi = writeText "extension.xpi" "";

  evaluate =
    browser: old: settings:
    let
      package = lib.makeOverridable (arguments: pkgs.emptyFile // { inherit arguments; }) old;
      inherit
        ((lib.evalModules {
          specialArgs = { inherit pkgs; };
          modules = [
            (import ../../modules/common sources)
            {
              programs.nixium.${browser} = settings // {
                inherit package;
              };
            }
          ];
        }).config.programs.nixium.${browser}.finalPackage
        )
        arguments
        ;
      scripts = lib.listToAttrs (
        map (script: lib.nameValuePair script.name script.declared) (
          lib.filter (file: file ? declared) arguments.extraPrefsFiles or [ ]
        )
      );
    in
    {
      inherit arguments scripts;
      policies = arguments.extraPolicies or { };
      preferences = scripts.preferences.shared or { };
      profiles = scripts.preferences.profiles or { };
    };
  firefox = evaluate "firefox" { };
  librewolf = evaluate "librewolf" { };

  controls = Value: Locked: { inherit Locked Value; };

  # LibreWolf has its policies in a file
  librewolfPolicies =
    evaluate "librewolf"
      {
        extraPoliciesFiles = [
          (json.generate "policies.json" {
            policies = {
              AIControls.PDFAltText.Value = "blocked";
              ExtensionSettings.${id} = {
                install_url = "https://example.org/latest.xpi";
                private_browsing = true;
              };
              FirefoxHome = {
                TopSites = false;
                Weather = false;
              };
              HttpsOnlyMode = "enabled";
            };
          })
        ];
      }
      {
        preferences = lib.mkDefault {
          "browser.ai.control.pdfjsAltText" = "available";
          "dom.security.https_only_mode" = false;
        };
        profileSettings.work.extraPreferences."browser.newtabpage.activity-stream.feeds.topsites" = true;
        extensions.${id}.updateUrl = "https://example.org/updates.json";
      };

  tests = {
    testNothing = {
      expr = (firefox { }).arguments;
      expected = {
        extraPolicies = { };
        extraPrefsFiles = [ ];
      };
    };

    testPackage = {
      expr =
        let
          own = writeText "own.cfg" "";
          package =
            evaluate "firefox"
              {
                extraPolicies.ExtensionSettings."other@example.org".installation_mode = "blocked";
                extraPrefsFiles = [ own ];
              }
              {
                extensions.${id} = { };
                preferences."browser.startup.page" = 3;
              };
        in
        {
          extensions = lib.attrNames package.policies.ExtensionSettings;
          isFirst = lib.head package.arguments.extraPrefsFiles == own;
        };
      expected = {
        extensions = [
          "other@example.org"
          id
        ];
        isFirst = true;
      };
    };

    testAI = {
      expr =
        (evaluate "firefox" { extraPolicies.AIControls.PDFAltText.Value = "available"; } {
          ai.enable = false;
          translate = true;
          policies = lib.mkDefault {
            GenerativeAI = {
              Chatbot = true;
              TabGroups = false;
            };
          };
          extraPolicies.AIControls.SpeechRecognition.Value = "available";
          profileSettings.work.preferences."browser.ai.control.smartWindow" = "enabled";
        }).policies.AIControls;
      expected = {
        CustomWidgets = controls "blocked" true;
        LinkPreviewKeyPoints = controls "blocked" true;
        PDFAltText = controls "available" false;
        SidebarChatbot = controls "available" false;
        SmartTabGroups = controls "blocked" true;
        SpeechRecognition = controls "available" false;
        # Not those with a preference: `SmartWindow` and `Translations`
      };
    };

    testTelemetry = {
      expr =
        let
          inherit (firefox { telemetry = false; }) policies preferences;
          own = firefox {
            telemetry = false;
            preferences."datareporting.healthreport.uploadEnabled" = true;
          };
        in
        {
          inherit policies preferences;
          own = own.policies;
        };
      expected = {
        policies = {
          DisableFirefoxStudies = true;
          DisableTelemetry = true;
        };
        preferences."browser.crashReports.unsubmittedCheck.autoSubmit2" = false;
        own.DisableFirefoxStudies = true;
      };
    };

    testPolicies = {
      expr =
        (firefox {
          homeButton = true;
          policies = lib.mkDefault { Proxy.Mode = null; };
        }).policies;
      expected.ShowHomeButton = true;
    };

    testProfiles = {
      expr = {
        inherit
          (firefox {
            startup = "last-session";
            profileSettings.work.startup = "home";
          })
          preferences
          profiles
          ;
      };
      expected = {
        preferences."browser.startup.page" = 3;
        profiles.work."browser.startup.page" = 1;
      };
    };

    # The policy would set it only once
    testBookmarksBar = {
      expr = {
        inherit
          (firefox {
            policies = lib.mkDefault { DisplayBookmarksToolbar = "always"; };
            profileSettings.work.bookmarksBar.show = false;
          })
          policies
          preferences
          profiles
          ;
      };
      expected = {
        policies = { };
        preferences."browser.toolbars.bookmarks.visibility" = "always";
        profiles.work."browser.toolbars.bookmarks.visibility" = "newtab";
      };
    };

    testSuggest = {
      expr = (firefox { preferences."browser.urlbar.suggest.quicksuggest.all" = false; }).policies;
      expected.FirefoxSuggest.WebSuggestions = false;
    };

    testSearch = {
      expr = {
        inherit
          (firefox {
            search = {
              engines.nix = {
                name = "NixOS";
                url = "https://example.org/?q={searchTerms}";
              };
              default = "nix";
              privateDefault = "DuckDuckGo";
              hidden = [ "Bing" ];
            };
          })
          policies
          preferences
          ;
      };
      expected = {
        policies.SearchEngines = {
          Add = [
            {
              Alias = "nix";
              Name = "NixOS";
              URLTemplate = "https://example.org/?q={searchTerms}";
            }
          ];
          Default = "NixOS";
          DefaultPrivate = "DuckDuckGo";
          Remove = [ "Bing" ];
        };
        preferences = {
          "browser.policies.runOncePerModification.setDefaultPrivateSearchEngine" = "";
          "browser.policies.runOncePerModification.setDefaultSearchEngine" = "";
          "browser.search.separatePrivateDefault" = true;
          "browser.search.separatePrivateDefault.enabled" = true;
          "browser.search.separatePrivateDefault.featureGate" = true;
          "browser.search.separatePrivateDefault.ui.enabled" = true;
        };
      };
    };

    testCookieRules = {
      expr = {
        firefox =
          (firefox {
            cookies = {
              default = "session-only";
              allow = [ "https://example.org" ];
            };
          }).policies;
        librewolf = (librewolf { thirdPartyCookies = "block"; }).policies;
      };
      expected = {
        firefox = {
          Cookies.Allow = [ "https://example.org" ];
          SanitizeOnShutdown = {
            Cookies = true;
            Exceptions = [ "https://example.org" ];
          };
        };
        librewolf.Cookies = {
          Behavior = "reject-foreign";
          Locked = true;
        };
      };
    };

    testContainers = {
      expr =
        let
          result = firefox {
            containers.work = {
              icon = "briefcase";
              color = "orange";
            };
          };
        in
        {
          inherit (result) preferences;
          inherit (result.scripts.containers) shared;
        };
      expected = {
        preferences = {
          "privacy.userContext.enabled" = true;
          "privacy.userContext.ui.enabled" = true;
        };
        shared.work = {
          color = "orange";
          icon = "briefcase";
          name = "work";
        };
      };
    };

    testCSS = {
      expr =
        let
          result = firefox {
            css.interface = "/* text */";
            profileSettings.work.css.websites = xpi;
          };
        in
        {
          inherit (result) preferences profiles;
          inherit (result.scripts) css;
          isOpen = lib.hasInfix "sandbox_enabled\", false" result.arguments.extraAutoConfig;
        };
      expected = rec {
        preferences."toolkit.legacyUserProfileCustomizations.stylesheets" = true;
        profiles.work = preferences;
        css = rec {
          shared.interface = "${writeText "nixium.css" "/* text */"}";
          profiles.work = shared // {
            websites = "${xpi}";
          };
        };
        isOpen = true;
      };
    };

    testExtension = {
      expr =
        let
          inherit
            (firefox {
              extensions.${id} = {
                inherit xpi;
                pinned = true;
                settings.theme = null;
              };
            })
            policies
            ;
        in
        {
          managed = policies."3rdparty".Extensions.${id};
          settings = removeAttrs policies.ExtensionSettings.${id} [ "install_url" ];
        };
      expected = {
        managed.theme = null;
        settings = {
          default_area = "navbar";
          installation_mode = "normal_installed";
          updates_disabled = true;
        };
      };
    };

    testExtensionUpdates = {
      expr =
        (librewolf {
          extensions.${id} = {
            mode = "force_installed";
            updateUrl = "https://example.org/updates.json";
          };
        }).policies.ExtensionSettings.${id};
      expected = {
        default_area = "menupanel";
        installation_mode = "force_installed";
        update_url = "https://example.org/updates.json";
      };
    };

    testStorage = {
      expr =
        (firefox {
          extensions.${id}.storage.sync.theme = {
            brightness = 80;
            name = "dark";
          };
          profileSettings.work.extensions.${id}.storage.sync.theme.brightness = 70;
        }).scripts.storage;
      expected =
        let
          theme = brightness: {
            ${id}.sync.theme = {
              inherit brightness;
              name = "dark";
            };
          };
        in
        {
          shared = theme 80;
          profiles.work = theme 70;
        };
    };

    testWebsites = {
      expr =
        let
          inherit
            ((firefox {
              websites."https://example.org" = {
                cookies.a.value = "shared";
                localStorage.a = 1;
              };
              profileSettings.work.websites."https://example.org" = {
                cookies.b = {
                  value._secret = "/run/token";
                  domain = "example.org";
                };
                indexedDB.a.b.c = null;
                localStorage.b.c = "d";
              };
            }).scripts.websites
            )
            shared
            profiles
            ;
          valuesOf = lib.mapAttrs (_: cookie: { inherit (cookie) host value; });
        in
        {
          shared = shared // {
            cookies = valuesOf shared.cookies;
          };
          work = profiles.work // {
            cookies = valuesOf profiles.work.cookies;
          };
        };
      expected = rec {
        shared = {
          cookies."a;example.org/" = {
            host = "example.org";
            value = "shared";
          };
          indexedDB = { };
          localStorage."https://example.org".a = 1;
        };
        work = {
          cookies = shared.cookies // {
            "b;.example.org/" = {
              host = ".example.org";
              value._secret = "/run/token";
            };
          };
          indexedDB."https://example.org".a.b.c = null;
          localStorage."https://example.org" = {
            a = 1;
            b.c = "d";
          };
        };
      };
    };

    testLibreWolf = {
      expr = {
        inherit (librewolfPolicies) preferences profiles;
        own =
          (librewolf {
            policies.LocalNetworkAccess.Enabled = false;
            extraPreferences."network.lna.enabled" = true;
          }).policies;
      };
      expected = {
        preferences = {
          "browser.ai.control.pdfjsAltText" = "available";
          "browser.newtabpage.activity-stream.feeds.topsites" = false;
          "dom.security.https_only_mode" = false;
          "pdfjs.enableAltText" = false;
        };
        profiles.work."browser.newtabpage.activity-stream.feeds.topsites" = true;
        own.LocalNetworkAccess.Enabled = false;
      };
    };

    testLibreWolfSuggestions = {
      expr = (librewolf { searchSuggestions = false; }).preferences;
      expected = {
        "browser.search.suggest.enabled" = false;
        "browser.urlbar.suggest.searches" = false;
      };
    };
  };

  failures = lib.debug.runTests tests;
  installed =
    (firefox { extensions.${id} = { inherit xpi; }; }).policies.ExtensionSettings.${id}.install_url;
in
lib.throwIf (failures != [ ]) (lib.generators.toPretty { } failures) testers.testEqualContents {
  assertion = "The policies of LibreWolf leave out what a preference sets";
  expected = json.generate "expected.json" {
    policies = {
      AIControls = { };
      ExtensionSettings.${id}.private_browsing = true;
      FirefoxHome.Weather = false;
    };
  };
  actual = runCommand "actual.json" { } ''
    cmp ${xpi} ${lib.removePrefix "file://" installed}
    cp ${lib.head librewolfPolicies.arguments.extraPoliciesFiles} "$out"
  '';
}
