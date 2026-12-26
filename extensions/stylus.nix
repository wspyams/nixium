{
  name = "Stylus";
  ids = {
    chromium = "clngdbkpkpeebahjckkjfobafhncgmne";
    firefox = "{7a7a4a92-a2a0-41d1-9fd7-1e92480d612d}";
  };
  repository = "openstyles/stylus";
  defaults = "src/js/prefs.js";
  object = "defaults";
  storage = "sync";
  path = [ "settings" ];
  # State of the interface, the account to sync with, and an object that it does not fill in
  omit = [
    "compactWidth"
    "editor.beautify"
    "editor.beautify.hotkey"
    "editor.colorpicker.color"
    "editor.colorpicker.hexUppercase"
    "editor.colorpicker.hotkey"
    "editor.general.expanded"
    "editor.lint.expanded"
    "editor.options"
    "editor.options.expanded"
    "editor.options.style.expanded"
    "editor.publish.expanded"
    "editor.toc.expanded"
    "headerWidth.edit"
    "headerWidth.install"
    "headerWidth.manage"
    "hotkey._execute_browser_action"
    "hotkey.openManage"
    "hotkey.styleDisableAll"
    "hotkey.toggleTab"
    "manage.actions.expanded"
    "manage.backup.expanded"
    "manage.filters.expanded"
    "manage.links.expanded"
    "manage.newUI.sort"
    "popup.findSort"
    "popup.toggler.expanded"
    "sync.enabled"
    "windowPosition"
    # Nothing reads this
    "popup.borders"
  ];
  values = {
    "editor.linter" = [
      "csslint"
      "stylelint"
    ];
    "editor.matchHighlight" = [
      ""
      "selection"
      "token"
    ];
    iconset = {
      auto = -1;
      dark = 0;
      light = 1;
    };
    "manage.searchMode" = [
      "all"
      "code"
      "meta"
      "name"
      "url"
    ];
    "schemeSwitcher.enabled" = [
      "dark"
      "light"
      "never"
      "system"
      "time"
    ];
  };
  descriptions = {
    badgeDisabled = "Badge color while styles are off.";
    badgeNormal = "Badge color.";
    disableAll = "Whether to turn off all styles.";
    "editor.autosaveDraft" = "Seconds between drafts, 0 for none.";
    "editor.keyMap" = "Name of the shortcuts, such as `\"vim\"`.";
    "editor.linter" = "What checks the code.";
    "editor.matchHighlight" =
      "What to highlight elsewhere: the word at the cursor, the selection, or nothing.";
    "editor.theme" = "Name of the CodeMirror theme.";
    exposeIframes = "Whether styles can tell that a page is in a frame.";
    iconset = "Color of the toolbar icon.";
    keepAlive = "Minutes that the extension stays in memory.";
    "manage.searchMode" = "What the search of the manager looks through.";
    newStyleAsUsercss = "Whether new styles are in the UserCSS format.";
    openEditInWindow = "Whether the editor opens in a window of its own.";
    patchCsp = "Whether to loosen the content security policy of sites for styles.";
    popupWidth = "Width of the popup in pixels.";
    "schemeSwitcher.enabled" = "What decides whether dark or light styles are used.";
    "schemeSwitcher.nightEnd" = "When the night ends, for `time`.";
    "schemeSwitcher.nightStart" = "When the night starts, for `time`.";
    show-badge = "Whether the toolbar button counts the styles of a page.";
    styleViaXhr = "Whether to apply styles before a page shows, through a synchronous request.";
    updateInterval = "Hours between updates of styles, 0 for never.";
    updateOnlyEnabled = "Whether to only update styles that are on.";
    urlInstaller = "Whether addresses that end in `.user.css` open the installer.";
  };
}
