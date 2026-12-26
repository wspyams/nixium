{
  name = "Control Panel for Twitter";
  ids = {
    chromium = "kpmjjdhbcfebfjgdnpjagcndoelnidfj";
    firefox = "{5cce4ab5-3d47-41b9-af5e-8203eea05245}";
  };
  defaults = "script.js";
  object = "DEFAULT_SETTINGS";
  storage = "local";
  path = [ "settings" ];
  omit = [
    "hideQuotesFrom"
    "mutedQuotes"
    "showPremiumReplyFollowersCountAmount"
  ];
  values = {
    darkModeTheme = [
      "dim"
      "gruvboxDarkSoft"
      "lightsOut"
      "monokaiExtended"
    ];
    disabledHomeTimelineRedirect = [
      "messages"
      "notifications"
    ];
    fontSize = [
      "default"
      "large"
      "small"
      "xLarge"
      "xSmall"
    ];
    hideNotifications = [
      "badges"
      "hide"
      "ignore"
    ];
    lightModeTheme = [
      "catppuccinLatte"
      "gruvboxLight"
      "light"
      "solarizedLight"
    ];
    navDensity = [
      "comfortable"
      "compact"
      "default"
    ];
    premiumBlueChecks = [
      "hide"
      "ignore"
      "replace"
    ];
    quoteTweets = [
      "hide"
      "ignore"
      "separate"
    ];
    retweets = [
      "hide"
      "ignore"
      "separate"
    ];
    sortReplies = [
      "liked"
      "recent"
      "relevant"
    ];
  };
  descriptions = {
    customCss = "CSS to add to the site.";
    premiumBlueChecks = "What to do with the check marks of paying accounts.";
    quoteTweets = "Whether posts with a quote stay, go, or get a timeline of their own.";
    retweets = "Whether reposts stay, go, or get a timeline of their own.";
  };
}
