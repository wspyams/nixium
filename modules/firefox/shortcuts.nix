{ id, specs }:
{ config, lib, ... }:
let
  inherit (lib) mkIf mkOption types;

  mkBool =
    description:
    mkOption {
      type = types.nullOr types.bool;
      default = null;
      inherit description;
    };
in
{
  imports = [
    (lib.modules.importApply ../common/shortcuts.nix {
      inherit specs;
      shortcuts = {
        policies = {
          "autofill.addresses" = [
            "AutofillAddress"
            "Whether to save and fill in addresses."
          ];
          "autofill.cards" = [
            "AutofillCreditCard"
            "Whether to save and fill in payment cards."
          ];
          "autofill.passwords" = [
            "OfferToSaveLogins"
            "Whether to offer to save passwords."
          ];
        };

        preferences = {
          density = [
            "browser.uidensity"
            "The size of the interface."
          ];
          doNotTrack = [
            "privacy.donottrackheader.enabled"
            "Whether to ask websites not to track you."
          ];
          httpsOnly = [
            "dom.security.https_only_mode"
            "Whether to warn before opening websites without HTTPS."
          ];
          protectedContent = [
            "media.eme.enabled"
            "Whether websites can play protected content."
          ];
          spellcheck = [
            "layout.spellcheckDefault"
            "Whether to check spelling."
          ];
          startup = [
            "browser.startup.page"
            "What the browser opens when it starts. `home` opens `preferences.\"browser.startup.homepage\"`. It can be changed in the browser, until it starts again."
          ];
          translate = [
            "browser.translations.automaticallyPopup"
            "Whether to offer to translate pages."
          ];

          # Zen
          compactMode = [
            "zen.view.compact.enable-at-startup"
            "Whether to hide the sidebar until you point at it."
          ];
          "tabs.onRight" = [
            "zen.tabs.vertical.right-side"
            "Whether the tabs are on the right side of the window."
          ];

          # Waterfox
          statusBar = [
            "browser.statusbar.enabled"
            "Whether to show the status bar."
          ];
          "tabs.tree" = [
            "browser.tabs.verticalTabs.tree.enabled"
            "Whether tabs are below the one that opened them. This needs `tabs.vertical`."
          ];
        }
        // lib.optionalAttrs (id != "zen") {
          "tabs.vertical" = [
            "sidebar.verticalTabs"
            "Whether to show the tabs in a column."
          ];
        };
      };
    })
  ];

  options = {
    bookmarksBar.show = mkBool "Whether to show the bookmarks bar on every page, not only on new tabs.";
    downloads = {
      askWhereToSave = mkBool "Whether to ask where to save each download.";
      directory = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Where downloads are saved.";
      };
    };
    hardwareAcceleration = mkBool "Whether to draw with the graphics card.";
    searchSuggestions = mkBool "Whether to send what you type in the address bar to get suggestions.";

    # Inside the type, where `preferences = lib.mkDefault { … }` does not lose to it
    preferences = mkOption {
      type = types.submodule {
        options."browser.toolbars.bookmarks.visibility" = mkOption {
          type = types.nullOr (
            types.enum [
              "always"
              "never"
              "newtab"
            ]
          );
          default = null;
          description = "When to show the bookmarks bar.";
        };
        config = lib.mkMerge (
          [
            (mkIf (config.bookmarksBar.show != null) {
              "browser.toolbars.bookmarks.visibility" = if config.bookmarksBar.show then "always" else "newtab";
            })
            (mkIf (config.downloads.askWhereToSave != null) {
              "browser.download.useDownloadDir" = !config.downloads.askWhereToSave;
            })
            (mkIf (config.downloads.directory != null) {
              "browser.download.dir" = config.downloads.directory;
              "browser.download.folderList" = 2;
            })
            (mkIf (config.hardwareAcceleration != null) {
              "layers.acceleration.disabled" = !config.hardwareAcceleration;
            })
            (mkIf (config.searchSuggestions != null) {
              "browser.search.suggest.enabled" = config.searchSuggestions;
              "browser.urlbar.suggest.searches" = config.searchSuggestions;
            })
          ]
          ++ lib.optional (id == "zen") (
            mkIf (config.layout != null) {
              "zen.view.sidebar-expanded" = config.layout != "collapsed";
              "zen.view.use-single-toolbar" = config.layout == "single";
            }
          )
          ++ lib.optional (id == "waterfox") (
            mkIf (config.style != null) {
              "browser.nova.enabled" = config.style == "nova";
              "browser.theme.waterfox.browserStyle" = config.style;
            }
          )
          # Floorp takes the style from this preference when both are not the same
          ++ lib.optional (id == "floorp") (
            mkIf (config.design.tabbar.tabbarStyle or null != null) {
              "sidebar.verticalTabs" = lib.mkOverride 1250 (config.design.tabbar.tabbarStyle == "vertical");
            }
          )
        );
      };
    };
  }
  // lib.optionalAttrs (id == "waterfox") {
    style = mkOption {
      type = types.nullOr (
        types.enum [
          "nova"
          "photon"
          "proton"
        ]
      );
      default = null;
      description = "The look of the interface.";
    };
  }
  // lib.optionalAttrs (id == "zen") {
    layout = mkOption {
      type = types.nullOr (
        types.enum [
          "single"
          "multiple"
          "collapsed"
        ]
      );
      default = null;
      description = "The layout of the toolbar: a `single` one in the sidebar, `multiple` ones, or a `collapsed` sidebar.";
    };
  };
}
