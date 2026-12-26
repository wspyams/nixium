{
  name = "Skip Redirect";
  ids.firefox = "skipredirect@sblask";
  defaults = "option-defaults.js";
  object = "DEFAULT_OPTIONS";
  storage = "local";
  types = {
    whitelist = "strings";
  };
  values = {
    mode = [
      "blacklist"
      "off"
      "whitelist"
    ];
  };
  descriptions = {
    blacklist = "Parts of addresses that are not skipped, if `mode` is `blacklist`.";
    contextMenuEnabled = "Whether to add entries to the context menu.";
    mode = "Whether to skip all but `blacklist`, only `whitelist`, or nothing.";
    no-skip-parameters-list = "Parameters of addresses that are not looked at.";
    notificationDuration = "Seconds that a notification shows.";
    notificationPopupEnabled = "Whether to say when a redirect was skipped.";
    skipRedirectsToSameDomain = "Whether to also skip redirects in the same domain.";
    syncListsEnabled = "Whether to sync the lists.";
    whitelist = "Parts of addresses that are skipped, if `mode` is `whitelist`.";
  };
}
