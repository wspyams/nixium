{
  name = "Control Panel for YouTube";
  ids = {
    chromium = "lodcanccmfbpjjpnngindkkmiehimile";
    firefox = "control-panel-for-youtube@jbscript.dev";
  };
  defaults = "default-settings.js";
  object = "DEFAULT_SETTINGS";
  storage = "local";
  path = [ "settings" ];
  omit = [ "hiddenChannels" ];
  values = {
    enforceTheme = [
      "dark"
      "default"
      "device"
      "light"
    ];
    hideWatchedThreshold = [
      "0"
      "25"
      "50"
      "75"
      "80"
      "85"
      "90"
      "95"
      "100"
    ];
    minimumGridItemsPerRow = [
      "+1"
      "+2"
      "+3"
      "3"
      "4"
      "5"
      "6"
      "auto"
    ];
    minimumShortsPerRow = [
      "4"
      "5"
      "6"
      "7"
      "8"
      "9"
      "auto"
    ];
    playerControlsBg = [
      "blur"
      "default"
      "transparent"
    ];
    searchThumbnailSize = [
      "large"
      "medium"
      "small"
      "xsmall"
    ];
    snapshotFormat = [
      "jpeg"
      "png"
    ];
    snapshotQuality = [
      "0.5"
      "0.75"
      "0.92"
      "1.0"
    ];
  };
  descriptions = {
    hideWatchedThreshold = "Percentage after which a video counts as watched.";
    redirectShorts = "Whether Shorts open in the normal player.";
  };
}
