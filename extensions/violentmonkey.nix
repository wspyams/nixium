{
  name = "Violentmonkey";
  ids = {
    chromium = "jinjaccalgkegednnccohejagnlnfdag";
    firefox = "{aecec67f-0d10-4fa7-b7c7-609a2db280cf}";
  };
  repository = "violentmonkey/violentmonkey";
  defaults = "src/common/options-defaults.js";
  object = "default";
  storage = "local";
  path = [ "options" ];
  # State, choices of dialogs, and what `updateCron` replaced
  omit = [
    "autoUpdate"
    "editorWindowPos"
    "filters"
    "filtersPopup"
    "importScriptData"
    "importSettings"
    "lastModified"
    "lastUpdate"
    "showAdvanced"
    "syncAutomatically"
    "syncScriptStatus"
    "valueEditor"
    # This needs a permission that only its options page can ask for
    "gmDownloadViaApi"
  ];
  values = {
    defaultInjectInto = [
      "auto"
      "content"
      "page"
    ];
    showBadge = [
      ""
      "total"
      "unique"
    ];
    uiTheme = [
      ""
      "dark"
      "light"
    ];
  };
  descriptions = {
    autoReload = "Whether to reload the page when a script was turned on or off.";
    badgeColorBlocked = "Badge color on sites where scripts cannot run.";
    blacklist = "Sites without scripts, one in each line.";
    blacklistNet = "Addresses that scripts cannot request, one in each line.";
    customCSS = "CSS for the pages of Violentmonkey.";
    defaultInjectInto = "Where scripts run if they do not say so. In Firefox, the first start turns `page` into `auto`.";
    editor = "The script editor.";
    "editor.autocompleteOnTyping" = "Milliseconds until suggestions show, 0 for none.";
    editorTheme = "CSS with the theme of the editor.";
    editorWindow = "Whether to edit scripts from the popup in a window of their own.";
    editorWindowSimple = "Whether that window has no toolbars.";
    exportNameTemplate = "Name of an exported file.";
    exportValues = "Whether an export has the values that scripts stored.";
    ffCsp = "Whether to loosen the content security policy of sites for scripts, in Firefox.";
    ffInject = "Whether to run scripts earlier, in Firefox.";
    gmCookieHttpOnly = "Whether scripts can read HttpOnly cookies.";
    helpForLocalFile = "Whether to explain how local files are installed.";
    notifyUpdates = "Whether to say when scripts were updated.";
    notifyUpdatesGlobal = "Whether this goes before what single scripts have set.";
    pageMenuCommands = "Whether the context menu has the commands of scripts.";
    popupWidth = "Width of the popup in pixels.";
    showBadge = "What the badge counts: `unique` scripts, their `total` runs, or nothing.";
    trackLocalFile = "Whether to update a script when its local file changes.";
    uiTheme = "Colors of the pages, `\"\"` for those of the system.";
    updateCron = "When to look for updates, as a cron schedule.";
    updateEnabledScriptsOnly = "Whether to only update scripts that are on.";
    xhrInject = "Whether to run scripts earlier through a synchronous request.";
  };
}
