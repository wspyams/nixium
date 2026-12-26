{
  name = "Simple Tab Groups";
  ids.firefox = "simple-tab-groups@drive4ik";
  defaults = "js/constants.js";
  object = "DEFAULT_OPTIONS";
  storage = "local";
  omit = [
    "autoBackupLastBackupTimeStamp"
    "contextMenuGroup"
    "contextMenuTab"
    "defaultGroupProps"
    "groups"
    "hotkeys"
    "lastCreatedGroupPosition"
  ];
  values = {
    theme = [
      "auto"
      "dark"
      "light"
    ];
  };
  descriptions = {
    alwaysAskNewGroupName = "Whether to ask for the name of a new group.";
    autoBackupByDayIndex = "Whether a backup replaces the one of the same day of the month before.";
    autoBackupIntervalValue = "Time between backups, in the unit set in the extension.";
    openManageGroupsInTab = "Whether the overview of groups opens in a tab.";
  };
}
