{
  formats,
  jq,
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

  # Writes down what the wrapper of nixpkgs would get
  package = lib.makeOverridable (json.generate "arguments.json");

  inherit
    ((lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [
        (import ../../modules/common sources)
        {
          programs.nixium = {
            firefox = {
              package = package {
                extraPolicies = {
                  AIControls.PDFAltText.Value = "available";
                  ExtensionSettings."other@example.org".installation_mode = "blocked";
                };
              };
              ai.enable = false;
              cookies = {
                default = "session-only";
                allow = [ "https://example.org" ];
              };
              telemetry = false;
              homeButton = true;
              css.interface = "/* text */";
              containers.work = {
                icon = "briefcase";
                color = "orange";
              };
              search = {
                engines.nix = {
                  name = "NixOS";
                  url = "https://example.org/?q={searchTerms}";
                };
                default = "nix";
                privateDefault = "DuckDuckGo";
                hidden = [ "Bing" ];
              };
              startup = "last-session";
              translate = true;
              preferences = {
                "browser.urlbar.suggest.quicksuggest.all" = false;
                "datareporting.healthreport.uploadEnabled" = true;
              };
              policies = lib.mkDefault {
                DisplayBookmarksToolbar = "always";
                GenerativeAI = {
                  Chatbot = true;
                  TabGroups = false;
                };
                Proxy.Mode = null;
              };
              extraPolicies.AIControls.SpeechRecognition.Value = "available";
              extensions.${id} = {
                inherit xpi;
                pinned = true;
                settings.theme = null;
                storage.sync.theme = {
                  brightness = 80;
                  name = "\"); */";
                };
              };
              websites."https://example.org" = {
                cookies = {
                  a.value._secret = "/run/token";
                  b.value = "shared";
                };
                localStorage.a = 1;
              };
              profileSettings.work = {
                websites."https://example.org" = {
                  cookies.b = {
                    value = "work";
                    domain = "example.org";
                    expires = 5;
                  };
                  indexedDB.a.b.c = null;
                  localStorage.b.c = "d";
                };
                css.websites = writeText "websites.css" "";
                bookmarksBar.show = false;
                startup = "home";
                preferences."browser.ai.control.smartWindow" = "enabled";
                extensions.${id}.storage.sync.theme.brightness = 70;
              };
            };
            librewolf = {
              package = package {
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
                      LocalNetworkAccess.Enabled = true;
                    };
                  })
                ];
                extraPrefsFiles = [ (writeText "librewolf.cfg" "const own = 1;\n") ];
              };
              ai.enable = false;
              searchSuggestions = false;
              thirdPartyCookies = "block";
              policies.LocalNetworkAccess.Enabled = false;
              extraPreferences."network.lna.enabled" = true;
              preferences = lib.mkDefault {
                "browser.ai.control.pdfjsAltText" = "available";
                "dom.security.https_only_mode" = false;
              };
              profileSettings.work.extraPreferences."browser.newtabpage.activity-stream.feeds.topsites" = true;
              extensions.${id} = {
                mode = "force_installed";
                updateUrl = "https://example.org/updates.json";
              };
            };
          };
        }
      ];
    }).config.programs.nixium
    )
    firefox
    librewolf
    ;

  cookie = name: value: {
    inherit name value;
    expires = null;
    host = "example.org";
    httpOnly = false;
    isHTTPS = true;
    path = "/";
    port = 443;
    sameSite = "lax";
    secure = true;
  };
  controls = Value: Locked: { inherit Locked Value; };
  theme = brightness: {
    ${id}.sync.theme = {
      inherit brightness;
      name = "\"); */";
    };
  };
in
assert !(librewolf ? telemetry);
testers.testEqualContents {
  assertion = "The packages get the policies and preferences";
  expected = json.generate "expected.json" [
    {
      extraAutoConfig = "pref(\"general.config.sandbox_enabled\", false);\n";
      extraPolicies = {
        "3rdparty".Extensions.${id}.theme = null;
        AIControls = {
          CustomWidgets = controls "blocked" true;
          LinkPreviewKeyPoints = controls "blocked" true;
          PDFAltText = controls "available" false;
          SidebarChatbot = controls "available" false;
          SmartTabGroups = controls "blocked" true;
          SpeechRecognition = controls "available" false;
        };
        Cookies.Allow = [ "https://example.org" ];
        DisableFirefoxStudies = true;
        ExtensionSettings = {
          "other@example.org".installation_mode = "blocked";
          ${id} = {
            default_area = "navbar";
            install_url = "file://extension.xpi";
            installation_mode = "normal_installed";
            updates_disabled = true;
          };
        };
        FirefoxSuggest.WebSuggestions = false;
        GenerativeAI = {
          Chatbot = true;
          TabGroups = false;
        };
        SanitizeOnShutdown = {
          Cookies = true;
          Exceptions = [ "https://example.org" ];
        };
        SearchEngines = {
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
        ShowHomeButton = true;
      };
    }
    [
      "const declared = JSON.parse(${
        builtins.toJSON (
          builtins.toJSON {
            shared = {
              "browser.crashReports.unsubmittedCheck.autoSubmit2" = false;
              "browser.policies.runOncePerModification.setDefaultPrivateSearchEngine" = "";
              "browser.policies.runOncePerModification.setDefaultSearchEngine" = "";
              "browser.search.separatePrivateDefault" = true;
              "browser.search.separatePrivateDefault.enabled" = true;
              "browser.search.separatePrivateDefault.featureGate" = true;
              "browser.search.separatePrivateDefault.ui.enabled" = true;
              "browser.startup.page" = 3;
              "browser.toolbars.bookmarks.visibility" = "always";
              "browser.translations.automaticallyPopup" = true;
              "browser.urlbar.suggest.quicksuggest.all" = false;
              "datareporting.healthreport.uploadEnabled" = true;
              "privacy.userContext.enabled" = true;
              "privacy.userContext.ui.enabled" = true;
              "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
            };
            profiles = {
              work = {
                "browser.ai.control.smartWindow" = "enabled";
                "browser.startup.page" = 1;
                "browser.toolbars.bookmarks.visibility" = "newtab";
                "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
              };
            };
          }
        )
      });"
      "const declared = JSON.parse(${
        builtins.toJSON (
          builtins.toJSON rec {
            shared.work = {
              color = "orange";
              icon = "briefcase";
              name = "work";
            };
            profiles.work = shared;
          }
        )
      });"
      "const declared = JSON.parse(${
        builtins.toJSON (
          builtins.toJSON rec {
            shared.interface = writeText "nixium.css" "/* text */";
            profiles.work = shared // {
              websites = writeText "websites.css" "";
            };
          }
        )
      });"
      "const declared = JSON.parse(${
        builtins.toJSON (
          builtins.toJSON {
            shared = theme 80;
            profiles.work = theme 70;
          }
        )
      });"
      "const declared = JSON.parse(${
        builtins.toJSON (
          builtins.toJSON {
            shared = {
              cookies = {
                "a;example.org/" = cookie "a" { _secret = "/run/token"; };
                "b;example.org/" = cookie "b" "shared";
              };
              indexedDB = { };
              localStorage."https://example.org".a = 1;
            };
            profiles.work = {
              cookies = {
                "a;example.org/" = cookie "a" { _secret = "/run/token"; };
                "b;.example.org/" = cookie "b" "work" // {
                  expires = 5;
                  host = ".example.org";
                };
                "b;example.org/" = cookie "b" "shared";
              };
              indexedDB."https://example.org".a.b.c = null;
              localStorage."https://example.org" = {
                a = 1;
                b.c = "d";
              };
            };
          }
        )
      });"
    ]
    {
      extraAutoConfig = "pref(\"general.config.sandbox_enabled\", false);\n";
      extraPolicies = {
        AIControls = {
          CustomWidgets = controls "blocked" true;
          LinkPreviewKeyPoints = controls "blocked" true;
          SidebarChatbot = controls "blocked" true;
          SmartTabGroups = controls "blocked" true;
          SmartWindow = controls "blocked" true;
          SpeechRecognition = controls "blocked" true;
          Translations = controls "blocked" true;
        };
        Cookies = {
          Behavior = "reject-foreign";
          Locked = true;
        };
        ExtensionSettings.${id} = {
          default_area = "menupanel";
          installation_mode = "force_installed";
          update_url = "https://example.org/updates.json";
        };
        LocalNetworkAccess.Enabled = false;
      };
    }
    # Without the policies that set a declared preference
    {
      policies = {
        AIControls = { };
        ExtensionSettings.${id}.private_browsing = true;
        FirefoxHome.Weather = false;
        LocalNetworkAccess.Enabled = true;
      };
    }
    [
      "const own = 1;"
      "const declared = JSON.parse(${
        builtins.toJSON (
          builtins.toJSON {
            shared = {
              "browser.ai.control.pdfjsAltText" = "available";
              "browser.newtabpage.activity-stream.feeds.topsites" = false;
              "browser.search.suggest.enabled" = false;
              "browser.urlbar.suggest.searches" = false;
              "dom.security.https_only_mode" = false;
              "network.lna.enabled" = true;
              "pdfjs.enableAltText" = false;
            };
            profiles = {
              work."browser.newtabpage.activity-stream.feeds.topsites" = true;
            };
          }
        )
      });"
    ]
  ];
  actual = runCommand "actual.json" { nativeBuildInputs = [ jq ]; } ''
    url=$(jq -r '.extraPolicies.ExtensionSettings["${id}"].install_url' ${firefox.finalPackage})
    cmp ${xpi} "''${url#file://}"

    # The policies, the policies of the package, and the lines of its preferences that differ
    show() {
      jq 'del(.extraPoliciesFiles, .extraPrefsFiles)' "$1"
      jq -r '.extraPoliciesFiles[]?' "$1" | xargs -r cat
      jq -r '.extraPrefsFiles[]' "$1" | xargs cat | grep -E '^const [a-z]* = (1|JSON).*;$' | jq -Rs 'split("\n")[:-1]'
    }
    { show ${firefox.finalPackage}; show ${librewolf.finalPackage}; } | jq -s --sort-keys '
      .[0].extraPolicies.ExtensionSettings["${id}"].install_url = "file://extension.xpi"
    ' > "$out"
  '';
}
