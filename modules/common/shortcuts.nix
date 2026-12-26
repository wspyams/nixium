{ specs }:
{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  inherit
    (import ./settings.nix {
      inherit lib;
      json = pkgs.formats.json { };
    })
    toType
    ;

  shortcuts = {
    policies = {
      "autofill.passwords" = [
        "PasswordManager"
        "Whether to offer to save passwords."
      ];
      homeButton = [
        "ShowHomeButton"
        "Whether to show the home button."
      ];
      startup = [
        "RestoreOnStartup"
        "What the browser opens when it starts. `urls` opens `policies.RestoreOnStartupURLs`."
      ];
      metrics = [
        "MetricsReporting"
        "Whether to send usage and crash data."
      ];

      # Brave
      aiChat = [
        "BraveAIChat"
        "Whether to have Leo, the AI assistant."
      ];
      news = [
        "BraveNews"
        "Whether to have Brave News."
      ];
      rewards = [
        "BraveRewards"
        "Whether to have Brave Rewards."
      ];
      talk = [
        "BraveTalk"
        "Whether to have Brave Talk."
      ];
      tor = [
        "Tor"
        "Whether to have private windows with Tor."
      ];
      vpn = [
        "BraveVPN"
        "Whether to have Brave VPN."
      ];
      "wallet.enable" = [
        "BraveWallet"
        "Whether to have Brave Wallet."
      ];

      # Edge
      "newTab.content" = [
        "NewTabPageContent"
        "Whether to show Microsoft content on new tabs."
      ];
      shopping = [
        "EdgeShoppingAssistant"
        "Whether to have the shopping assistant."
      ];
      sidebar = [
        "HubsSidebar"
        "Whether to have the sidebar."
      ];
    };

    localState = {
      batterySaver = [
        "performance_tuning.battery_saver_mode.state"
        "When to save battery."
      ];
      hardwareAcceleration = [
        "hardware_acceleration_mode.enabled"
        "Whether to draw with the graphics card."
      ];
      "memorySaver.enable" = [
        "performance_tuning.high_efficiency_mode.state"
        "Whether to free the memory of inactive tabs."
      ];
      "memorySaver.level" = [
        "performance_tuning.high_efficiency_mode.aggressiveness"
        "How soon inactive tabs lose their memory."
      ];
      runInBackground = [
        "background_mode.enabled"
        "Whether to keep running after the last window closes."
      ];
      toasts = [
        "settings.toast.alert_level"
        "Which short messages the browser shows."
      ];

      # Helium
      crashReports = [
        "helium.crash_reporting.mode"
        "What to do with crash reports."
      ];
      density = [
        "helium.browser.ui_density"
        "The size of the interface."
      ];

      # Brave
      "domains.ens" = [
        "brave.ens.resolve_method"
        "Whether to open Ethereum Name Service domains."
      ];
      "domains.ensOffchain" = [
        "brave.ens.offchain_resolve_method"
        "Whether to look up Ethereum Name Service domains off the chain."
      ];
      "domains.sns" = [
        "brave.sns.resolve_method"
        "Whether to open Solana Name Service domains."
      ];
      "domains.unstoppable" = [
        "brave.unstoppable_domains.resolve_method"
        "Whether to open Unstoppable Domains."
      ];
    };

    preferences = {
      "ai.assistant" = [
        "glic.assistant_selection"
        "Which Gemini assistant to use."
      ];
      "ai.passwordChange" = [
        "optimization_guide.password_change_submission_setting_state"
        "Whether AI may change passwords for you."
      ];
      "ai.suggestions" = [
        "optimization_guide.contextual_cueing_setting_state"
        "Whether AI makes suggestions for the open page."
      ];
      "ai.wallpapers" = [
        "optimization_guide.wallpaper_search_setting_state"
        "Whether AI can make wallpapers."
      ];
      "ai.writing" = [
        "optimization_guide.compose_setting_state"
        "Whether AI helps with writing."
      ];
      "autofill.addresses" = [
        "autofill.profile_enabled"
        "Whether to save and fill in addresses."
      ];
      "autofill.cards" = [
        "autofill.credit_card_enabled"
        "Whether to save and fill in payment cards."
      ];
      "bookmarksBar.show" = [
        "bookmark_bar.show_on_all_tabs"
        "Whether to show the bookmarks bar on every page, not only on new tabs."
      ];
      "clearData.timeRange" = [
        "browser.clear_data.time_period"
        "The time range that is selected when you clear browsing data."
      ];
      doNotTrack = [
        "enable_do_not_track"
        "Whether to ask websites not to track you."
      ];
      "downloads.askWhereToSave" = [
        "download.prompt_for_download"
        "Whether to ask where to save each download."
      ];
      "downloads.directory" = [
        "download.default_directory"
        "Where downloads are saved."
      ];
      forwardButton = [
        "browser.show_forward_button"
        "Whether to show the forward button."
      ];
      httpsOnly = [
        "https_only_mode_enabled"
        "Whether to warn before opening websites without HTTPS."
      ];
      pageColors = [
        "settings.a11y.requested_page_colors"
        "High contrast colors for websites."
      ];
      preloading = [
        "net.network_prediction_options"
        "How much to load before you open it."
      ];
      protectedContent = [
        "profile.default_content_setting_values.protected_media_identifier"
        "Whether websites can play protected content."
      ];
      searchSuggestions = [
        "search.suggest_enabled"
        "Whether to send what you type in the address bar to get suggestions."
      ];
      spellcheck = [
        "browser.enable_spellchecking"
        "Whether to check spelling."
      ];
      theme = [
        "extensions.theme.system_theme"
        "Whether the browser looks like GTK or Qt applications."
      ];
      thirdPartyCookies = [
        "profile.cookie_controls_mode"
        "Whether to block third-party cookies. `off` blocks none outside of private windows."
      ];
      translate = [
        "translate.enabled"
        "Whether to offer to translate pages."
      ];

      # Helium
      layout = [
        "helium.browser.layout"
        "The layout of the tabs and the toolbar."
      ];
      zenMode = [
        "helium.browser.zen_mode"
        "Whether to hide the interface."
      ];

      # Brave
      "newTab.background" = [
        "brave.new_tab_page.show_background_image"
        "Whether to show an image on new tabs."
      ];
      "newTab.clock" = [
        "brave.new_tab_page.show_clock"
        "Whether to show a clock on new tabs."
      ];
      "newTab.page" = [
        "brave.new_tab_page.shows_options"
        "What new tabs show."
      ];
      "newTab.stats" = [
        "brave.new_tab_page.show_stats"
        "Whether to show what Brave blocked on new tabs."
      ];
      offTheRecord = [
        "brave.request_otr.request_otr_action_option"
        "Whether to forget visits to sensitive websites that ask for it."
      ];
      sidebar = [
        "brave.sidebar.sidebar_show_option"
        "When to show the sidebar."
      ];
      "tabs.hover" = [
        "brave.tabs.hover_mode"
        "What appears when you point at a tab."
      ];
      "tabs.minWidth" = [
        "brave.tabs.min_width_mode"
        "How narrow tabs can get."
      ];
      "tabs.vertical" = [
        "brave.tabs.vertical_tabs_enabled"
        "Whether to show the tabs in a column."
      ];
      "wallet.cardano" = [
        "brave.wallet.default_cardano_wallet"
        "The wallet for Cardano."
      ];
      "wallet.ethereum" = [
        "brave.wallet.default_wallet2"
        "The wallet for Ethereum."
      ];
      "wallet.simulateTransactions" = [
        "brave.wallet.transaction_simulation_opt_in_status"
        "Whether to simulate transactions before you confirm them."
      ];
      "wallet.solana" = [
        "brave.wallet.default_solana_wallet"
        "The wallet for Solana."
      ];

      # Vivaldi
      "addressBar.position" = [
        "vivaldi.address_bar.position"
        "The side of the window with the address bar."
      ];
      "bookmarksBar.display" = [
        "vivaldi.bookmarks.bar.display"
        "Whether bookmarks show their name, their icon or both."
      ];
      "bookmarksBar.position" = [
        "vivaldi.bookmarks.bar.position"
        "The side of the window with the bookmarks bar."
      ];
      "calendar.weekStart" = [
        "vivaldi.calendar.start_of_week"
        "The first day of the week."
      ];
      loadImages = [
        "vivaldi.page.image_loading"
        "When to load images."
      ];
      "mail.layout" = [
        "vivaldi.mail.view_layout"
        "How the list of messages and the open message are arranged."
      ];
      menu = [
        "vivaldi.menu.display"
        "Whether the menu is behind the Vivaldi button or a bar at the top."
      ];
      "panels.position" = [
        "vivaldi.panels.position"
        "The side of the window with the panels."
      ];
      "speedDial.size" = [
        "vivaldi.startpage.speed_dial.size"
        "The size of the speed dials."
      ];
      statusBar = [
        "vivaldi.status_bar.display"
        "How to show the status bar."
      ];
      "tabs.doubleClick" = [
        "vivaldi.tabs.double_click"
        "What a double click on a tab does."
      ];
      "tabs.newPosition" = [
        "vivaldi.tabs.new_placement"
        "Where new tabs open."
      ];
      "tabs.onClose" = [
        "vivaldi.tabs.activation.on_close"
        "Which tab is next when you close one."
      ];
      "tabs.position" = [
        "vivaldi.tabs.bar.position"
        "The side of the window with the tab bar."
      ];
      "tabs.stacking" = [
        "vivaldi.tabs.stacking.mode"
        "How tab stacks are shown."
      ];
    };
  };

  switch = [
    "off"
    "on"
  ];

  mkShortcut =
    set: name:
    { key, description }:
    let
      spec = specs.${set}.${key} or { type = "boolean"; };
      names = lib.attrNames (spec.names or { });
      path = lib.splitString "." name;
    in
    {
      options = lib.setAttrByPath path (
        lib.mkOption {
          type = lib.types.nullOr (
            if names == switch then
              lib.types.bool
            else if names != [ ] then
              lib.types.enum names
            else
              toType spec
          );
          default = null;
          description =
            "${description} Sets `${set}.\"${key}\"`."
            + lib.optionalString (set == "policies") " It cannot be changed in the browser.";
        }
      );
      config = lib.mkIf (lib.getAttrFromPath path config != null) {
        ${set}.${key} = lib.mkDerivedConfig (lib.getAttrFromPath path options) (
          value:
          if names != switch then
            value
          else if value then
            "on"
          else
            "off"
        );
      };
    };

  modules = lib.concatLists (
    lib.mapAttrsToList (
      set: entries:
      lib.mapAttrsToList (
        name: entry:
        mkShortcut set name {
          key = lib.head entry;
          description = lib.last entry;
        }
      ) (lib.filterAttrs (_: entry: (specs.${set} // specs.aliases) ? ${lib.head entry}) entries)
    ) shortcuts
  );
in
{
  options = lib.foldl' lib.recursiveUpdate { } (map (module: module.options) modules);
  config = lib.mkMerge (map (module: module.config) modules);
}
