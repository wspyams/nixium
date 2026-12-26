{
  name = "User-Agent Switcher";
  ids.firefox = "user-agent-switcher@ninetailed.ninja";
  defaults = "background/main.js";
  object = "OPTIONS_DEFAULT";
  storage = "local";
  omit = [
    "available"
    "available-changed"
    "edit-mode"
    "override-popup-size"
    "popup-collapsed"
    "random-categories"
    "random-interval"
    "random-jitter"
  ];
  descriptions = {
    random-enabled = "Whether to choose another browser from time to time.";
    show-badge-text = "Whether the toolbar button shows the chosen browser.";
  };
}
