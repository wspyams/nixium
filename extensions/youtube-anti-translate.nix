{
  name = "YouTube Anti Translate";
  ids = {
    chromium = "ndpmhjnlfkgfalaieeneneenijondgag";
    firefox = "youtube-anti-translate-mv3@namakeingo.co.uk";
  };
  defaults = "src/options.js";
  object = "storage.sync.get";
  storage = "sync";
  omit = [
    "subtitlesLanguage"
    "whiteListUntranslateAudio"
    "whiteListUntranslateChannelBranding"
    "whiteListUntranslateChapters"
    "whiteListUntranslateDescription"
    "whiteListUntranslateThumbnail"
    "whiteListUntranslateTitle"
  ];
  descriptions = {
    autoreloadOption = "Whether to reload pages after a change.";
    disabled = "Whether to stop changing anything.";
    subtitlesEnabled = "Whether to choose the subtitles.";
    untranslateAudio = "Whether to play the original audio.";
    untranslateAudioOnlyAI = "Whether to only do so for audio that a machine made.";
  };
}
