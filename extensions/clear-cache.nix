{
  name = "Clear Cache";
  ids.firefox = "clearcache@michel.de.almeida";
  defaults = "background.js";
  object = "defaultSettings";
  storage = "local";
  omit = [
    "currentTabOnly"
    "debug"
    "lastMigrationVersion"
  ];
  values = {
    timePeriod = [
      "15min"
      "1hour"
      "24hours"
      "1week"
      "all"
    ];
  };
  descriptions = {
    dataTypes = "What to clear, such as `\"cache\"` and `\"cookies\"`.";
    notification = "Whether to say when something failed.";
    notifySuccess = "Whether to say when it is done.";
    reload = "Whether to reload the tab afterwards.";
    timePeriod = "How far back to clear.";
  };
}
