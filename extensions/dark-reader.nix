{
  name = "Dark Reader";
  ids = {
    chromium = "eimadpbcbfnmbkopoojfekhnkhdbieeh";
    firefox = "addon@darkreader.org";
  };
  repository = "darkreader/darkreader";
  defaults = "src/defaults.ts";
  object = "DEFAULT_SETTINGS";
  storage = "sync";
  # Otherwise it reads its settings from `local`
  fixed.local.syncSettings = true;
  note = ''
    With any of these, it reads all of its settings from the `sync` storage. What you changed yourself
    while it kept them in the `local` one no longer applies.
  '';
  partial = [
    "theme"
    "time"
  ];
  omit = [
    # Its first start resets these
    "disabledFor"
    "enabledByDefault"
    "enabledFor"
    "previewNewDesign"
    "previewNewestDesign"
    "schemeVersion"
    "syncSettings"
    "theme.immediateModify"
  ];
  values."theme.mode" = {
    light = 0;
    dark = 1;
  };
  descriptions = {
    automation = "When to turn dark mode on and off by itself.";
    "automation.behavior" = "Whether to turn off, or to switch to the light scheme.";
    "automation.enabled" = "Whether `mode` has an effect.";
    "automation.mode" = "What decides: the hours in `time`, the system, or the sun at `location`.";
    changeBrowserTheme = "Whether to also change the theme of the browser.";
    customThemes = "Themes of single sites, each with `url`, a list, and a whole `theme`.";
    detectDarkTheme = "Whether to leave sites alone that are already dark.";
    enableContextMenus = "Whether to add entries to the context menu.";
    enableForPDF = "Whether to darken PDF files.";
    enableForProtectedPages = "Whether to run on pages that the browser protects.";
    enabled = "Whether Dark Reader changes pages.";
    fetchNews = "Whether to look for news of Dark Reader.";
    location = "Where you are, for `automation.mode = \"location\"`.";
    presets = "Themes for lists of sites, each with `id`, `name`, `urls` and a whole `theme`.";
    syncSitesFixes = "Whether to download new fixes for sites.";
    theme = "How pages look.";
    "theme.brightness" = "Brightness in percent.";
    "theme.contrast" = "Contrast in percent.";
    "theme.engine" = "How pages are changed. `dynamicTheme` looks best.";
    "theme.fontFamily" = "The font, if `useFont` is on.";
    "theme.grayscale" = "Grayscale in percent.";
    "theme.sepia" = "Sepia in percent.";
    "theme.stylesheet" = "CSS to add, for `staticTheme`.";
    "theme.textStroke" = "How much bolder text is, from 0 to 1.";
    time = "The hours for `automation.mode = \"time\"`.";
    "time.activation" = "When dark mode turns on, such as `\"18:00\"`.";
    "time.deactivation" = "When dark mode turns off, such as `\"9:00\"`.";
  };
}
