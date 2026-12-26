{
  name = "uBlock Origin";
  ids.firefox = "uBlock0@raymondhill.net";
  instead = "ublock-origin-lite";
  schema = "managed_storage.json";
  storage = "managed";
  partial = [
    "toAdd"
    "toOverwrite"
  ];
  # One string with a whole backup in it
  omit = [ "adminSettings" ];
  descriptions = {
    advancedSettings = "Advanced settings, each as `[ name value ]` with a string as value.";
    disableDashboard = "Whether to keep people out of the dashboard.";
    disabledPopupPanelParts = "Parts of the popup to remove, such as `\"globalStats\"`.";
    toAdd = "What is added at every start.";
    "toAdd.trustedSiteDirectives" = "Sites on which nothing is blocked.";
    toOverwrite = "What replaces yours at every start.";
    "toOverwrite.filterLists" =
      "Filter lists by name or address, such as `\"easylist\"`. `\"user-filters\"` keeps your own filters on.";
    "toOverwrite.filters" = "Your own filters, one in each string.";
    "toOverwrite.trustedSiteDirectives" = "Sites on which nothing is blocked.";
    userSettings = "Settings of the dashboard, each as `[ name value ]` with a string as value.";
  };
}
