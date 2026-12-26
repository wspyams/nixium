{
  name = "Auto Tab Discard";
  ids = {
    chromium = "jhnleheckmknfcgijgkadoemagpecfol";
    firefox = "{c2c003ee-bd69-42a2-b0e9-6f34222cb046}";
  };
  schema = "schema.json";
  storage = "managed";
  omit = [
    "./plugins/blank/core.js"
    "./plugins/focus/core.js"
    "./plugins/force/core.js"
    "./plugins/new/core.js"
    "./plugins/next/core.js"
    "./plugins/previous/core.js"
    "./plugins/trash/core.js"
    "./plugins/unloaded/core.js"
    "./plugins/youtube/core.js"
    "click"
    "faqs"
    "log"
    "split-view"
    # These only work with the plugins above
    "force.hostnames"
    "trash.period"
    "trash.unloaded"
    "trash.whitelist-url"
  ];
  descriptions = {
    audio = "Whether to keep tabs that play audio.";
    battery = "Whether to only unload tabs while the device runs on its battery.";
    favicon = "Whether to mark the icons of unloaded tabs.";
    form = "Whether to keep tabs with a form that was not sent.";
    idle = "Whether to only unload tabs while the device is idle.";
    idle-timeout = "Seconds until the device counts as idle.";
    memory-enabled = "Whether to keep tabs that use little memory, by `memory-value`.";
    memory-value = "Megabytes of memory for `memory-enabled`.";
    number = "How many inactive tabs have to be open before any is unloaded.";
    online = "Whether to only unload tabs while the device is online.";
    period = "Seconds without use after which a tab is unloaded.";
    pinned = "Whether to keep pinned tabs.";
    prepends = "Text before the title of unloaded tabs.";
    whitelist = "Sites whose tabs are kept, such as `\"example.org\"`, or regular expressions that start with `re:`.";
    whitelist-url = "The only sites whose tabs are unloaded, for `mode = \"url-based\"`.";
  };
}
