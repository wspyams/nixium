{
  name = "Block Site";
  ids = {
    chromium = "lebiggkccaodkkmjeimmbogdedcpnmfb";
    firefox = "{54e2eb33-18eb-46ad-a4e4-1329c29f6e17}";
  };
  defaults = "data/options/index.js";
  object = "DEFAULTS";
  storage = "local";
  omit = [
    "contexts"
    "disable-actions-options"
    "disable-actions-page"
    "initialBlock"
    "map"
    "no-password-on-add"
    "no-password-on-unlock"
    "notes"
    "pause-periods"
    "per-site-pause-max-size"
    "popup"
    "schedule"
    "schedule-offset"
    "schedules"
    "sha256"
    "unlock-default"
    "unlock-periods"
    "wrong"
  ];
  types = {
    blocked = "strings";
  };
  descriptions = {
    blocked = "Sites to block, such as `\"example.org\"`.";
    close = "Seconds after which a blocked page closes, 0 for never.";
    css = "CSS of the page that shows instead.";
    initialBlockCurrent = "Whether to offer the current site when you add one.";
    message = "Text on the page that shows instead.";
    notification = "Whether to show notifications.";
    redirect = "Address to open instead of blocked sites.";
    reverse = "Whether to block everything but these sites.";
    timeout = "Seconds for which a site is unlocked.";
    title = "Whether the page shows the title of the site.";
  };
}
