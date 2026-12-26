{
  name = "enhanced-h264ify";
  ids = {
    chromium = "omkfmpieigblcllmkgbflkikinpkodlk";
    firefox = "{9a41dee2-b924-4161-a971-7fb35c053a4a}";
  };
  defaults = "src/content_script.js";
  object = "storage.local.get";
  storage = "local";
  descriptions = {
    block_60fps = "Whether to turn off videos with 60 frames a second.";
    block_av1 = "Whether to turn off AV1.";
    block_h264 = "Whether to turn off H.264.";
    block_mp4a = "Whether to turn off AAC audio.";
    block_opus = "Whether to turn off Opus audio.";
    block_vp8 = "Whether to turn off VP8.";
    block_vp9 = "Whether to turn off VP9.";
    disable_LN = "Whether to turn off that all videos get the same loudness.";
  };
}
