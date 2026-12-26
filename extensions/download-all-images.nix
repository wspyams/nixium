{
  name = "Download All Images";
  ids = {
    chromium = "nnffbdeachhbpfapjklmpnmjcgamcdmm";
    firefox = "{32af1358-428a-446d-873e-5f8eb5f2a72e}";
  };
  defaults = "data/options/index.js";
  object = "storage.local.get";
  storage = "local";
  omit = [
    "debug-save"
    "faqs"
    "json"
  ];
  descriptions = {
    dig-delay = "Milliseconds between linked pages.";
    head-delay = "Milliseconds between requests for the sizes of images.";
    height = "Height of the window in pixels.";
    notify = "Whether to show notifications.";
    width = "Width of the window in pixels.";
  };
}
