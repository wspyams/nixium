{
  name = "Popup Blocker";
  ids = {
    chromium = "aefkmifgmaafnojlojpnekbpbmjiiogg";
    firefox = "{de22fd49-c9ab-4359-b722-b3febdc3a0b0}";
  };
  defaults = "config.js";
  object = "config";
  storage = "local";
  omit = [
    "domain"
    "faqs"
    "issue"
    "last-update"
    "rules"
    "silent"
    "simulate-allow"
    "wot"
  ];
  types = {
    block-page-redirection-hostnames = "strings";
  };
  values = {
    default-action = [
      "ignore"
      "open-tab"
      "popup-denied"
      "popup-redirect"
    ];
    placement = [
      "bl"
      "br"
      "tl"
      "tr"
    ];
    whitelist-mode = [
      "popup-hosts"
      "top-hosts"
    ];
  };
  descriptions = {
    badge = "Whether the toolbar button counts blocked popups.";
    countdown = "Seconds until `default-action`.";
    default-action = "What to do when nobody answers.";
    numbers = "How many requests show at once.";
    placement = "Corner of the page for requests, such as `tr` for the top right.";
    popup-hosts = "Sites that popups can always open.";
    timeout = "Seconds that a request shows.";
    top-hosts = "Sites that can always open popups.";
    whitelist-mode = "Which of the two lists counts.";
    width = "Width of a request in pixels.";
  };
}
