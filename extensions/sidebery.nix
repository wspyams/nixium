{
  name = "Sidebery";
  ids.firefox = "{3c078156-979c-498b-8990-85f7987dd929}";
  repository = "mbnuqw/sidebery";
  defaults = "src/defaults/settings.ts";
  object = "DEFAULT_SETTINGS";
  storage = "local";
  path = [ "settings" ];
  omit = [
    "syncName"
    "syncUseGoogleDrive"
    "syncUseGoogleDriveApi"
    "syncUseGoogleDriveApiClientId"
    # A start turns these off, unless you gave it their permissions
    "hideFoldedTabs"
    "hideInact"
    "hideUnloadedTabs"
    "newTabCtxReopen"
    "previewTabs"
    "selWinScreenshots"
    "snapAutoExport"
    # Nothing reads this
    "skipEmptyPanels"
  ];
  descriptions = {
    activateAfterClosing = "Which tab comes next after the active one was closed.";
    autoFoldTabs = "Whether to fold other branches when one is opened.";
    colorScheme = "Colors: of the theme of Firefox (`ff`), of the system (`sys`), dark or light.";
    colorizeTabs = "Whether tabs get a color.";
    density = "How close tabs are to each other.";
    discardFolded = "Whether to unload tabs in folded branches.";
    markWindow = "Whether the title of the window says that the sidebar is open.";
    markWindowPreface = "What it says.";
    moveNewTab = "Where a new tab goes.";
    moveNewTabParent = "Where a tab goes that another one opened.";
    moveNewTabPin = "Where a tab goes that a pinned one opened.";
    nativeScrollbars = "Whether to use the scrollbars of Firefox.";
    navBarLayout = "Where the bar with the panels is.";
    omniSwitchToPanel = "Whether the address bar can switch panels.";
    pinnedTabsPosition = "Where pinned tabs are.";
    previewTabsMode = "Whether the preview is in the sidebar (`i`) or in the page (`p`).";
    rmChildTabs = "Which tabs under a closed one are closed too.";
    snapInterval = "Time between snapshots, 0 for never.";
    snapLimit = "How many snapshots to keep, 0 for all.";
    syncUseFirefox = "Whether to sync through your Firefox account.";
    tabRmBtn = "When a tab shows its close button.";
    tabsTree = "Whether tabs form a tree.";
    tabsTreeLimit = "How deep the tree can be.";
    theme = "Look of the sidebar.";
    warnOnMultiTabClose = "When to ask before closing several tabs.";
  };
}
