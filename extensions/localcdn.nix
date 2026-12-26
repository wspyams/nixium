{
  name = "LocalCDN";
  ids.firefox = "{b86e4813-687a-43e6-ab65-0bde4ab75758}";
  defaults = "core/constants.js";
  object = "SettingDefaults";
  storage = "local";
  # It can also keep its settings in `sync`
  fixed.local.storageType = "local";
  note = ''
    With any of these, it reads all of its settings from the `local` storage. What you changed yourself
    while it kept them in the `sync` one no longer applies.
  '';
  omit = [
    "amountInjected"
    "defaultRangeStatistic"
    "enforceStaging"
    "internalStatisticsData"
    "lastMappingUpdate"
    "storageType"
    "xhrTestDomain"
  ];
  values = {
    selectedIcon = [
      "Default"
      "Grey"
      "Light"
    ];
    updateNotification = {
      never = 0;
      rules = 1;
      always = 2;
    };
  };
  descriptions = {
    allowedDomainsGoogleFonts = "Sites that can load Google Fonts, such as `{ \"example.org\" = true; }`.";
    allowlistedDomains = "Sites on which LocalCDN is off, such as `{ \"example.org\" = true; }`.";
    blockGoogleFonts = "Whether to block Google Fonts.";
    blockMissing = "Whether to block files that LocalCDN does not have.";
    changeBadgeColorMissingResources = "Whether the badge changes its color when a file is missing.";
    disablePrefetch = "Whether to stop the browser from connecting ahead of time.";
    domainsManipulateDOM = "Sites whose HTML is changed, such as `{ \"example.org\" = true; }`.";
    enableLogging = "Whether to keep a log.";
    internalStatistics = "Whether to count which files were replaced, on this machine only.";
    negateHtmlFilterList = "Whether `domainsManipulateDOM` lists the sites that are not changed.";
    showIconBadge = "Whether the toolbar button counts replaced files.";
    stripMetadata = "Whether to remove cookies and the like from requests that are let through.";
    updateNotification = "When to open a page after an update.";
  };
}
