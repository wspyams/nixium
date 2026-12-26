{
  name = "h264ify";
  ids = {
    chromium = "aleakchihdccplidncghkekgioiakgal";
    firefox = "jid1-TSgSxBhncsPBWQ@jetpack";
  };
  defaults = "src/inject/content_script.js";
  object = "storage.local.get";
  storage = "local";
  descriptions = {
    battery_only = "Whether to only do so while the device runs on its battery.";
    block_60fps = "Whether to turn off videos with 60 frames a second.";
    enable = "Whether YouTube only gets to use H.264.";
  };
}
