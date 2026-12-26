{
  name = "Privacy Badger";
  ids = {
    chromium = "pkehgijcmpdhfbdbbnkijodmdjhbjlgp";
    firefox = "jid1-MnnxcxisBPnSXQ@jetpack";
  };
  defaults = "js/background.js";
  object = "defaultSettings";
  storage = "local";
  path = [ "settings_map" ];
  omit = [
    "seenComic"
    "showDisabledSitesTip"
    "showExpandedTrackingSection"
    "widgetSiteAllowlist"
  ];
  types = {
    disabledSites = "strings";
    widgetReplacementExceptions = "strings";
  };
  descriptions = {
    checkForDNTPolicy = "Whether to ask sites if they respect Do Not Track, and then let them load.";
    disabledSites = "Domains on which Privacy Badger is off.";
    disableGoogleNavErrorService = "Whether to turn off suggestions for addresses that do not load, in Chromium.";
    disableHyperlinkAuditing = "Whether to stop links from reporting clicks.";
    disableNetworkPrediction = "Whether to stop the browser from connecting ahead of time.";
    disableTopics = "Whether to turn off the Topics API of Chrome.";
    hideBlockedElements = "Whether to hide the empty places of blocked elements.";
    learnInIncognito = "Whether to also learn in private windows.";
    learnLocally = "Whether to learn new trackers from the pages you visit. Sites could notice this.";
    sendDNTSignal = "Whether to tell sites not to track or sell your data.";
    showCounter = "Whether the toolbar button counts trackers.";
    showIntroPage = "Whether to open a page after the installation.";
    showNonTrackingDomains = "Whether to also list domains that do not track.";
    widgetReplacementExceptions = "Names of widgets not to replace, such as `\"YouTube\"`.";
  };
}
