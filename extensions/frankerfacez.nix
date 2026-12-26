{
  name = "FrankerFaceZ";
  ids = {
    chromium = "fadndhdgpmmaapbmfcknlfgcflmmmieb";
    firefox = "frankerfacez@frankerfacez.com";
  };
  storage = "indexedDB";
  path = [
    "FFZ"
    "settings"
  ];
  record = {
    prefix = "p:0:";
    value = "v";
  };
  # Its source declares each setting on its own, with conditions, so these are the useful ones
  types = {
    "channel.auto-skip-trailer" = "boolean";
    "channel.raids.no-autojoin" = "boolean";
    "chat.emotes.limit-size" = "boolean";
    "chat.font-size" = "integer";
    "chat.lines.alternate" = "boolean";
    "chat.points.auto-rewards" = "boolean";
    "chat.points.show-callouts" = "boolean";
    "chat.rich.enabled" = "boolean";
    "chat.scrollback-length" = "integer";
    "directory.hide-promoted" = "boolean";
    "directory.hide-vodcasts" = "boolean";
    "layout.swap-sidebars" = "boolean";
    "layout.turbo-cta" = "boolean";
    "player.compressor.default" = "boolean";
    "player.mute-click" = "boolean";
  };
  descriptions = {
    "channel.auto-skip-trailer" = "Whether to skip the trailer of a channel.";
    "channel.raids.no-autojoin" = "Whether to stay when a channel starts a raid.";
    "chat.emotes.limit-size" = "Whether very large emotes of Twitch are made smaller.";
    "chat.font-size" = "Size of the text in chat in pixels.";
    "chat.lines.alternate" = "Whether every other line in chat has another background.";
    "chat.points.auto-rewards" = "Whether to collect channel points by itself.";
    "chat.points.show-callouts" = "Whether chat shows messages about channel points.";
    "chat.rich.enabled" = "Whether chat shows a preview of linked clips and videos.";
    "chat.scrollback-length" = "How many lines chat keeps.";
    "directory.hide-promoted" = "Whether to hide promoted streams.";
    "directory.hide-vodcasts" = "Whether to hide reruns.";
    "layout.swap-sidebars" = "Whether chat is on the left.";
    "layout.turbo-cta" = "Whether to show the button for Twitch Turbo.";
    "player.compressor.default" = "Whether the audio compressor is on at first.";
    "player.mute-click" = "Whether a middle click mutes the player.";
  };
}
