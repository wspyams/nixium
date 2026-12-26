{
  name = "Vimium C";
  ids = {
    chromium = "hfjbmagddngcpeloejdejnfgbamkjaeg";
    firefox = "vimium-c@gdh1995.cn";
  };
  repository = "gdh1995/vimium-c";
  # Its versions have no tags, so this has to follow by hand
  tag = "719036af2cdc6eddd81465343af6e2690a0272eb";
  defaults = "background/settings.ts";
  object = "defaults_";
  storage = "local";
  omit = [
    "extAllowList"
    "keyboard"
    "showAdvancedCommands"
    "vomnibarOptions"
    "vomnibarPage"
    # This needs a permission that only its options page can ask for
    "allBrowserUrls"
  ];
  values = {
    autoDarkMode = {
      off = 0;
      on = 1;
      auto = 2;
    };
    autoReduceMotion = {
      off = 0;
      on = 1;
      auto = 2;
    };
  };
  descriptions = {
    autoDarkMode = "Whether its interface is dark, `auto` for the same as the browser.";
    autoReduceMotion = "Whether its interface has fewer animations, `auto` for the same as the browser.";
    clipSub = "Rules that change copied or pasted text, one in each line.";
    exclusionListenHash = "Whether the rules look again when the part after `#` changes.";
    exclusionOnlyFirstMatch = "Whether only the first rule that fits counts.";
    exclusionRules = ''
      Sites with other keys. For example `{ pattern = ":https://example.org/"; passKeys = "j k"; }`
      leaves `j` and `k` to the site, and `passKeys = ""` turns Vimium C off there.
    '';
    filterLinkHints = "Whether to find links by their text.";
    grabBackFocus = "Whether to stop pages from focusing a field when they load.";
    hideHud = "Whether to hide the messages at the bottom of the page.";
    keyMappings = "Your own shortcuts, one in each line, such as `map j scrollDown`.";
    keyupTime = "Milliseconds after which a key that is held counts as released.";
    linkHintCharacters = "The letters that links get.";
    linkHintNumbers = "The digits that links get with `filterLinkHints`.";
    localeEncoding = "Encoding of text in old search engines, such as `\"gbk\"`.";
    mouseReachable = "Whether links only count when the mouse could reach them.";
    newTabUrl = "Address of new tabs, `\"\"` for that of the browser.";
    nextPatterns = "Texts of links to the next page, with commas between them.";
    notifyUpdate = "Whether to say when Vimium C was updated.";
    omniBlockList = "Words that hide a page from the search bar, one in each line.";
    preferBrowserSearch = "Whether to search with the default search engine of the browser.";
    previousPatterns = "Texts of links to the previous page, with commas between them.";
    regexFindMode = "Whether to search with regular expressions.";
    scrollStepSize = "Pixels that `j` and `k` scroll.";
    searchEngines = "Search engines, one in each line, such as `w: https://www.wikipedia.org/w/index.php?search=%s Wikipedia`.";
    searchUrl = "Address of the default search engine, with `%s` and its name.";
    showActionIcon = "Whether the toolbar button shows if Vimium C runs on the page.";
    showInIncognito = "Whether the search bar shows pages of private windows.";
    titleIgnoreList = "Pages whose title is not shown, one in each line.";
    userDefinedCss = "CSS for its interface.";
    waitForEnter = "Whether to wait for Enter when only one link is left.";
  };
}
