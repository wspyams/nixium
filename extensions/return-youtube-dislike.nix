{
  name = "Return YouTube Dislike";
  ids = {
    chromium = "gebbhagfogifgggkldgodflihgfeippi";
    firefox = "{762f9885-5a13-4abd-9c77-433dcd38b8fd}";
  };
  repository = "Anarios/return-youtube-dislike";
  defaults = "Extensions/combined/src/state.js";
  object = "extConfig";
  storage = "sync";
  omit = [ "disableLogging" ];
  values = {
    colorTheme = [
      "accessible"
      "classic"
      "hibiscus"
      "neon"
    ];
    numberDisplayFormat = [
      "compactLong"
      "compactShort"
      "standard"
    ];
    tooltipPercentageMode = [
      "both"
      "dash_dislike"
      "dash_like"
      "only_dislike"
      "only_like"
    ];
  };
  descriptions = {
    coloredBar = "Whether the bar under the buttons has colors.";
    coloredThumbs = "Whether the thumbs have colors.";
    disableVoteSubmission = "Whether to keep your own votes from the server.";
    hideClutterButtons = "Whether to hide other buttons next to the votes.";
    hidePremiumTeaser = "Whether to hide what is offered to supporters.";
    numberDisplayFormat = "How to write numbers.";
    numberDisplayReformatLikes = "Whether to write likes the same way.";
    showTooltipPercentage = "Whether the tooltip of the bar has percentages.";
    tooltipPercentageMode = "Which percentages that are.";
  };
}
