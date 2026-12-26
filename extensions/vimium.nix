{
  name = "Vimium";
  ids = {
    chromium = "dbepggeogbaibhgnhhndojpepiihcmeb";
    firefox = "{d7742d87-e61d-4b78-b8a1-b469842139fa}";
  };
  defaults = "lib/settings.js";
  object = "defaultOptions";
  storage = "sync";
  # Without it, the extension takes the settings for those of a version before 2.0 and stops
  fixed.sync.settingsVersion = "2.4.2";
  omit = [ "helpDialog_showAdvancedCommands" ];
  values.newTabDestination = [
    "browserNewTabPage"
    "customUrl"
    "vimiumNewTabPage"
  ];
  descriptions = {
    exclusionRules = ''
      Sites with other keys. For example `{ pattern = "https?://example.org/*"; passKeys = "jk"; }`
      leaves `j` and `k` to the site, and `passKeys = ""` turns Vimium off there.
    '';
    filterLinkHints = "Whether to find links by their text.";
    grabBackFocus = "Whether to stop pages from focusing a field when they load.";
    hideHud = "Whether to hide the messages at the bottom of the page.";
    ignoreKeyboardLayout = "Whether keys work the same in every keyboard layout.";
    keyMappings = "Your own shortcuts, one in each line, such as `map j scrollDown`.";
    linkHintCharacters = "The letters that links get.";
    linkHintNumbers = "The digits that links get with `filterLinkHints`.";
    newTabCustomUrl = "Address for `newTabDestination = \"customUrl\"`.";
    newTabDestination = "What a new tab opens.";
    nextPatterns = "Texts of links to the next page, with commas between them.";
    openVomnibarOnNewTabPage = "Whether the new tab page of Vimium starts with the search bar open.";
    previousPatterns = "Texts of links to the previous page, with commas between them.";
    regexFindMode = "Whether to search with regular expressions.";
    scrollStepSize = "Pixels that `j` and `k` scroll.";
    searchEngines = "Search engines, one in each line, such as `w: https://www.wikipedia.org/w/index.php?search=%s Wikipedia`.";
    searchUrl = "Address of the default search engine.";
    userDefinedLinkHintCss = "CSS of the labels on links.";
    waitForEnterForFilteredHints = "Whether to wait for Enter when only one link is left.";
  };
}
