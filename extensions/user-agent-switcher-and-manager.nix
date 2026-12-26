{
  name = "User-Agent Switcher and Manager";
  ids = {
    chromium = "bhchdcejhohfmigjafbampogmaanbfkg";
    firefox = "{a6c4a591-f1b2-4f03-b3ff-767e5bedf4e7}";
  };
  defaults = "data/options/index.js";
  object = "storage.local.get";
  storage = "local";
  omit = [
    "custom"
    "parser"
    "popular-browsers"
    "popular-oss"
    "remote-address"
    "user-styling"
    "userAgentData"
  ];
  types = {
    blacklist = "strings";
    whitelist = "strings";
  };
  values = {
    mode = [
      "blacklist"
      "custom"
      "whitelist"
    ];
  };
  descriptions = {
    blacklist = "Sites that get the real browser, if `mode` is `blacklist`.";
    mode = "Which list counts.";
    pageContextMenus = "Whether to add entries to the context menu.";
    protected = "Addresses that always get the real browser.";
    whitelist = "The only sites that get another browser, if `mode` is `whitelist`.";
  };
}
