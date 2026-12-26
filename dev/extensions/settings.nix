# What the test cannot find out by itself:
# - `values` for settings that need something specific
# - `indirect`, for settings whose name the extension puts together
# - `errors`, parts of those that a value leads to here although the extension works
# - `hidden`, if it shows its settings only on websites
let
  theme = {
    brightness = 90;
    contrast = 100;
    darkColorScheme = "Default";
    darkSchemeBackgroundColor = "#181a1b";
    darkSchemeTextColor = "#e8e6e3";
    engine = "dynamicTheme";
    fontFamily = "Inter";
    grayscale = 0;
    lightColorScheme = "Default";
    lightSchemeBackgroundColor = "#dcdad7";
    lightSchemeTextColor = "#181a1b";
    mode = 1;
    scrollbarColor = "";
    selectionColor = "auto";
    sepia = 0;
    styleSystemControls = false;
    stylesheet = "";
    textStroke = 0;
    useFont = false;
  };
in
{
  "7tv" = {
    hidden = true;
    values = {
      "chat.emote_scale_factor" = 2;
      "chat.emote_spacing" = 0.5;
      "chat.tooltips.delay_duration" = 300;
    };
  };
  auto-tab-discard.values = {
    idle-timeout = 600;
    "max.single.discard" = 20;
    memory-value = 90;
    number = 7;
    period = 1200;
    prepends = "Zz";
    simultaneous-jobs = 3;
  };
  bitwarden.values.environment = {
    api = "https://example.org/api";
    base = "https://example.org";
    events = "https://example.org/events";
    icons = "https://example.org/icons";
    identity = "https://example.org/identity";
    notifications = "https://example.org/notifications";
    webVault = "https://example.org";
  };
  block-site.values = {
    css = "body { color: red; }";
    message = "Blocked";
    redirect = "https://example.org";
  };
  clear-cache.values.dataTypes = [ "history" ];
  clearurls.values = {
    hashURL = "https://example.org/hash";
    ruleURL = "https://example.org/rules.json";
  };
  control-panel-for-twitter.values.customCss = "body { color: red; }";
  dark-reader = {
    hidden = true;
    values = {
      customThemes = [
        {
          url = [ "example.org" ];
          inherit theme;
        }
      ];
      location = {
        latitude = 50;
        longitude = 10;
      };
      presets = [
        {
          id = "preset-1";
          name = "Soft";
          urls = [ "example.com" ];
          inherit theme;
        }
      ];
      "theme.darkColorScheme" = "Dracula";
      "theme.fontFamily" = "Inter";
      "theme.lightColorScheme" = "Gruvbox";
      "theme.scrollbarColor" = "auto";
      "theme.selectionColor" = "#123456";
      "theme.stylesheet" = "body { color: red; }";
      "time.activation" = "20:00";
      "time.deactivation" = "8:00";
    };
  };
  keepassxc-browser = {
    # KeePassXC does not run here
    errors = [ "a connection to the server at ws://localhost:7581/" ];
    values = {
      defaultGroup = "Web";
      defaultPasskeyGroup = "Keys";
    };
  };
  markdownload.values = {
    backmatter = "End";
    disallowedChars = "[]#";
    frontmatter = "Start";
    imagePrefix = "images/";
    obsidianFolder = "Web";
    title = "{baseURI}";
  };
  offline-qr-code-generator = {
    # It picks a tip by chance
    errors = [ "no tips to show available anymore" ];
    values.qrBackgroundColor = "#123456";
  };
  popup-blocker.values.scope = [ "https://*/*" ];
  sidebery.values = {
    copyMultiBullet = "* ";
    copyTemplates = "Text:%T";
    copyTreeIndent = "  ";
    ctxMenuIgnoreContainers = "Bank";
    fontFamily = "Inter";
    markWindowPreface = "[Tabs] ";
    omniMoveToGroupPrefix = "g";
    omniMoveToPanelPrefix = "m";
    omniReopenInCtrPrefix = "r";
    omniSwitchToPanelPrefix = "p";
    searchBookmarksShortcut = "Alt+B";
    searchHistoryShortcut = "Alt+H";
    snapAutoExportPath = "Tabs/%Y.%M.%D";
    tabsBadgeRules = "urgent";
  };
  simple-tab-groups.values.autoBackupFolderName = "Tabs";
  singlefile.values = {
    customStylesheet = "body { color: red; }";
    filenameReplacementCharacter = "-";
    filenameTemplate = "{page-title}.{filename-extension}";
    infobarPositionBottom = "8px";
    infobarPositionLeft = "8px";
    infobarPositionRight = "8px";
    infobarPositionTop = "8px";
    infobarTemplate = "Saved";
    removedElementsSelector = "nav";
  };
  skip-redirect.indirect = [ "syncListsEnabled" ];
  sponsorblock.values.categorySelections = [
    {
      name = "sponsor";
      option = 1;
    }
  ];
  stylus = {
    indirect = [
      "editor.colorpicker.maxHeight"
      "exposeIframes.sites"
      "exposeIframes.sitesOnly"
      "patchCsp.sites"
      "patchCsp.sitesOnly"
      "styleViaASS.sites"
      "styleViaASS.sitesOnly"
      "styleViaXhr.sites"
      "styleViaXhr.sitesOnly"
    ];
    values = {
      "editor.keyMap" = "vim";
      "editor.theme" = "monokai";
      "editor.toggle.hotkey" = "Alt-E";
      "exposeIframes.sites" = "example.org";
      "patchCsp.sites" = "example.org";
      "schemeSwitcher.nightEnd" = "07:00";
      "schemeSwitcher.nightStart" = "20:00";
      "styleViaASS.sites" = "example.org";
      "styleViaXhr.sites" = "example.org";
    };
  };
  twp.values = {
    alwaysTranslateLangs = [ "de" ];
    enabledServices = [ "bing" ];
    langsToTranslateWhenHovering = [ "fr" ];
    neverTranslateLangs = [ "es" ];
  };
  ublock-origin.errors = [ "Unknown localization message nodashboardnotice" ];
  ublock-origin.values = {
    advancedSettings = [
      [
        "autoUpdatePeriod"
        "2"
      ]
    ];
    disabledPopupPanelParts = [ "globalStats" ];
    "toOverwrite.filterLists" = [
      "user-filters"
      "ublock-filters"
    ];
    "toOverwrite.filters" = [ "example.org##.advertisement" ];
    userSettings = [
      [
        "autoUpdate"
        "false"
      ]
    ];
  };
  vimium.values = {
    exclusionRules = [
      {
        pattern = "https?://example.org/*";
        passKeys = "jk";
      }
    ];
    keyMappings = "map j scrollUp";
    linkHintCharacters = "asdf";
    linkHintNumbers = "1234";
    newTabCustomUrl = "https://example.org";
    nextPatterns = "next";
    previousPatterns = "previous";
    searchEngines = "e: https://example.org/?q=%s Example";
    searchUrl = "https://example.org/?q=";
    userDefinedLinkHintCss = "div { color: red; }";
  };
  vimium-c.values = {
    clipSub = "p=a=b=";
    exclusionRules = [
      {
        pattern = ":https://example.org/";
        passKeys = "j k";
      }
    ];
    # It adds the first line itself
    keyMappings = "#!no-check\nmap j scrollUp";
    linkHintCharacters = "asdfgh";
    linkHintNumbers = "1234";
    localeEncoding = "big5";
    newTabUrl = "https://example.org/";
    nextPatterns = "next";
    omniBlockList = "secret";
    previousPatterns = "previous";
    searchEngines = "e: https://example.org/?q=%s Example";
    searchUrl = "https://example.org/?q=%s Example";
    titleIgnoreList = "example.org";
    userDefinedCss = "div { color: red; }";
  };
  violentmonkey.values = {
    blacklist = "https://example.org/*";
    blacklistNet = "https://example.org/*";
    customCSS = "body { color: red; }";
    defaultInjectInto = "content";
    editorTheme = ".CodeMirror { color: red; }";
    exportNameTemplate = "scripts";
    updateCron = "0 6 * * *";
  };
}
