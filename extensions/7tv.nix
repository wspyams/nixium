{
  name = "7TV";
  ids = {
    chromium = "lppmekppnliemjclknbagdhoocikieoi";
    firefox = "seventv-next@7tv.app";
  };
  # Its source is not public. `types` and `values` list what its package has
  storage = "local";
  path = [
    "7tv.settings.v2.global"
    "values"
  ];
  fixed.local."7tv.settings.v2.global".scope = "global";
  types = {
    "chat.emote_scale_factor" = "number";
    "chat.emote_spacing" = "number";
    "chat.tooltips.compact_emotes" = "boolean";
    "chat.tooltips.cosmetics_enabled" = "boolean";
    "chat.tooltips.delay_duration" = "integer";
    "chat.tooltips.emotes_enabled" = "boolean";
    "chat.url_previews.7tv_emotes" = "boolean";
    "chat.url_previews.youtube" = "boolean";
    "ui.emote_menu.autofocus_search" = "boolean";
    "ui.emote_menu.hover_preview" = "boolean";
    "ui.emote_menu.keyboard_shortcut" = "boolean";
  };
  values = {
    "chat.unlisted_emotes_mode" = [
      "blur"
      "hide"
      "show"
    ];
    "ui.corner_style" = [
      "rounded"
      "sharp"
    ];
    "ui.emote_menu.default_tab" = [
      "7TV"
      "BTTV"
      "EMOJI"
      "FAVORITE"
      "FFZ"
      "PLATFORM"
    ];
    "ui.image_format_7tv" = [
      "AVIF"
      "WEBP"
    ];
    "vanity.paints_drop_shadows" = {
      none = 0;
      all = 1;
      one = 2;
    };
  };
  descriptions = {
    "chat.emote_scale_factor" = "Size of emotes in chat, from 0.25 to 3. It is 1 by default.";
    "chat.emote_spacing" = "Space around emotes in chat, from -1 to 1. It is -0.5 by default.";
    "chat.tooltips.compact_emotes" = "Whether the tooltip of an emote has text only.";
    "chat.tooltips.cosmetics_enabled" = "Whether badges and name colors in chat have a tooltip.";
    "chat.tooltips.delay_duration" = "Milliseconds until a tooltip shows, up to 1500.";
    "chat.tooltips.emotes_enabled" = "Whether emotes in chat have a tooltip.";
    "chat.unlisted_emotes_mode" = "What to do with emotes that 7TV has not approved.";
    "chat.url_previews.7tv_emotes" = "Whether links to emotes show the emote.";
    "chat.url_previews.youtube" = "Whether links to YouTube show the video.";
    "ui.corner_style" = "Shape of the corners.";
    "ui.emote_menu.autofocus_search" = "Whether the emote menu starts in its search field.";
    "ui.emote_menu.default_tab" = "What the emote menu shows first.";
    "ui.emote_menu.hover_preview" = "Whether the emote menu shows a large emote on hover.";
    "ui.emote_menu.keyboard_shortcut" = "Whether the emote menu has a keyboard shortcut.";
    "ui.image_format_7tv" = "Format of the images.";
    "vanity.paints_drop_shadows" = "How many shadows a name can have.";
  };
}
