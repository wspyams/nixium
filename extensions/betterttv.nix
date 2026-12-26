{
  name = "BetterTTV";
  ids = {
    chromium = "ajopnjidmegmdimjlfnijceegpefgped";
    firefox = "firefox@betterttv.net";
  };
  repository = "night/betterttv";
  tag = "{version}";
  defaults = "src/constants.js";
  object = "SettingDefaultValues";
  storage = "localStorage";
  website = "https://www.twitch.tv";
  path = [ "bttv_settings" ];
  note = ''
    They are in `websites`, with all that applies there. Declaring one switch of a group, such as
    `sidebar.stories`, also sets the others in it to their defaults.
  '';
  flags = {
    autoClaim = "AutoClaimFlags";
    autoPlay = "AutoPlayFlags";
    channelPoints = "ChannelPointsFlags";
    chat = "ChatFlags";
    emotes = "EmoteTypeFlags";
    onScreenEffects = "OnScreenEffectFlags";
    sidebar = "SidebarFlags";
    usernames = "UsernameFlags";
  };
  omit = [
    # Lists with IDs that only its page makes
    "blacklistKeywords"
    "selfBotCommandsList"
    "selfBotTimersList"
    # These need an account
    "selfBot"
    "chatbotCommandAutocomplete"
    # This is for YouTube, which has settings of its own
    "emoteAutocomplete"
    # Nothing reads this
    "channelPointsMessageHighlights"
  ];
  types = {
    anonChatBlacklistedChannels = "strings";
    anonChatWhitelistedChannels = "strings";
    autoJoinRaidsBlacklistedChannels = "strings";
    autoJoinRaidsWhitelistedChannels = "strings";
  };
  values = {
    chatLayout = {
      left = 1;
      right = 2;
    };
    deletedMessages = {
      default = 0;
      show = 1;
      hide = 2;
      highlight = 3;
    };
    emoteMenu = {
      off = 0;
      own-button = 1;
      replace = 2;
    };
  };
  descriptions = {
    anonChat = "Whether to read chats without joining them.";
    anonChatBlacklistedChannels = "Channels where `anonChat` is the other way around, if it is off.";
    anonChatWhitelistedChannels = "Channels where `anonChat` is the other way around, if it is on.";
    "autoClaim.drops" = "Whether to claim drops.";
    autoJoinRaids = "Whether to follow when a channel raids another one.";
    autoJoinRaidsBlacklistedChannels = "Channels where this is the other way around, if it is on.";
    autoJoinRaidsWhitelistedChannels = "Channels where this is the other way around, if it is off.";
    autoModView = "Whether to open the moderator view in your own chats.";
    autoPlay = "What plays without a click.";
    "autoPlay.fp-video" = "The video on the front page.";
    "autoPlay.offline-channel-video" = "Videos on the page of a channel that is offline.";
    "autoPlay.vod-recommendation-autoplay" = "The next video after a recording.";
    autoTheatreMode = "Whether the player starts in theatre mode.";
    autoThemeMode = "Whether Twitch is dark when the system is.";
    "channelPoints.auto-claim" = "Whether to claim bonus points.";
    "channelPoints.channel-points" = "Whether to show channel points in chat.";
    "channelPoints.message-highlights" = "Whether to show messages that were highlighted with points.";
    chat = "What chats show.";
    "chat.chat-message-history" = "Whether the arrow keys bring back what you wrote.";
    "chat.community-highlights" = "Hype trains, polls, drops and the like above the chat.";
    "chat.sub-notice" = "Messages about subscriptions.";
    chatLayout = "Side of the player that the chat is on.";
    clickToPlay = "Whether a click on the player pauses it.";
    darkenedMode = "Whether Twitch is dark.";
    deletedMessages = "What to do with deleted messages: what Twitch does, show them, hide them, or show and mark them.";
    emoteMenu = "Whether BetterTTV has an emote menu with a button of its own, or replaces that of Twitch.";
    emoteMenuWidth = "Largest width of the emote menu in pixels.";
    "emotes.animated-emotes" = "Whether emotes move.";
    "emotes.animated-personal-emotes" = "Whether the personal emotes of others move.";
    "emotes.emote-modifiers" = "Whether an emote can change the one after it.";
    "emotes.seventv-emotes" = "Emotes of 7TV. They are on by default if it was installed once.";
    "emotes.seventv-unlisted-emotes" = "Emotes of 7TV that it did not approve.";
    highlightFeedback = "Whether a highlighted message plays a sound.";
    highlightFirstTimeChatters = "Whether to mark the first message of somebody.";
    maxPinnedHighlights = "How many highlighted messages stay at the top, for `pinnedHighlights`.";
    muteInvisiblePlayer = "Whether to mute the player while its tab is hidden.";
    pinnedHighlights = "Whether highlighted messages stay at the top of the chat.";
    playerExtensions = "Whether the player shows extensions of Twitch.";
    primePromotions = "Whether to show offers of Prime Gaming.";
    reducedMotion = "Whether BetterTTV has fewer animations.";
    reverseChatDirection = "Whether new messages come in at the top.";
    scrollVolumeControl = "Whether the mouse wheel changes the volume of the player.";
    showDirectoryLiveTab = "Whether the page of followed channels starts with those that are live.";
    sidebar = "What the sidebar of Twitch shows.";
    "sidebar.auto-expand-channels" = "Whether to load all followed channels.";
    splitChat = "Whether every other message has another background.";
    tabCompletionEmotePriority = "Whether Tab completes emotes before names.";
    tabCompletionTooltip = "Whether Tab shows what it can complete.";
    timeoutHighlights = "Whether highlighted messages at the top go after a while.";
    "usernames.localized" = "Names in the script of their language.";
    "usernames.readable" = "Colors with enough contrast.";
    whispers = "Whether to show private messages.";
  };
}
