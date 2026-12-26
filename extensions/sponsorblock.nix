{
  name = "SponsorBlock";
  ids = {
    chromium = "mnjggcdmjocbbbhaepdhchncahnbgone";
    firefox = "sponsorBlocker@ajay.app";
  };
  repository = "ajayyy/SponsorBlock";
  tag = "{version}";
  defaults = "src/config.ts";
  object = "syncDefaults";
  type = "SBConfig";
  storage = "sync";
  # Without it, the first start adds a category to `categorySelections`
  fixed.sync.chapterCategoryAdded = true;
  # Counters, notices that were seen, and objects whose missing parts it does not fill in
  omit = [
    "actuallySubmitKeybind"
    "allowExpirements"
    "barTypes"
    "categoryPillColors"
    "categoryPillUpdate"
    "checkForUnlistedVideos"
    "closeSkipNoticeKeybind"
    "colorPalette"
    "deArrowInstalled"
    "defaultCategory"
    "donateClicked"
    "downvoteKeybind"
    "hideDiscordLaunches"
    "hideDiscordLink"
    "hookUpdate"
    "isVip"
    "minutesSaved"
    "nextChapterKeybind"
    "payments"
    "permissions"
    "previewKeybind"
    "previousChapterKeybind"
    "renderSegmentsAsChapters"
    "scrollToEditTimeUpdate"
    "serverAddress"
    "showChapterInfoMessage"
    "showDeArrowInSettings"
    "showDeArrowPromotion"
    "showPopupDonationCount"
    "showZoomToFillError2"
    "shownDeArrowPromotion"
    "skipCount"
    "skipKeybind"
    "skipToHighlightKeybind"
    "sponsorTimesContributed"
    "startSponsorKeybind"
    "submissionCountSinceCategories"
    "submitKeybind"
    "testingServer"
    "upvoteKeybind"
    "useVirtualTime"
    "ytInfoPermissionGranted"
    # This needs a permission that only its page can ask for
    "invidiousInstances"
    "supportInvidious"
  ];
  descriptions = {
    allowScrollingToEdit = "Whether scrolling over a time changes it while you edit a segment.";
    audioNotificationOnSkip = "Whether to play a sound after a skip.";
    autoHideInfoButton = "Whether the info button of the player hides by itself.";
    autoSkipOnMusicVideos = "Whether to skip all segments of videos that have a non-music segment.";
    categorySelections = ''
      What to do with each category. This replaces the whole list, and a category that is not in it is
      off. For example `{ name = "sponsor"; option = 2; }`, where 0 shows it in the bar, 1 offers to
      skip and 2 skips.
    '';
    cleanPopup = "Whether the popup only shows the most important things.";
    disableSkipping = "Whether to stop skipping.";
    dontShowNotice = "Whether to hide the notice after a skip.";
    forceChannelCheck = "Whether to wait for the name of the channel before the first skip.";
    fullVideoLabelsOnThumbnails = "Whether thumbnails say when a whole video is an advertisement.";
    fullVideoSegments = "Whether to show when a whole video belongs to a category.";
    manualSkipOnFullVideo = "Whether to only offer skips in videos that belong to a category as a whole.";
    minDuration = "How many seconds a segment has to last.";
    muteSegments = "Whether to use segments that mute instead of skipping.";
    noticeVisibilityMode = "How the notice after a skip looks.";
    segmentListDefaultTab = "What the list in the popup shows first.";
    showCategoryWithoutPermission = "Whether to also offer categories that you may not submit yet.";
    showTimeWithSkips = "Whether to show the length of the video without its segments.";
    showUpcomingNotice = "Whether to show a notice before a skip.";
    showUpsells = "Whether to show what can be bought.";
    skipNonMusicOnlyOnYoutubeMusic = "Whether to only skip non-music segments on YouTube Music.";
    skipNoticeDuration = "How many seconds the notice after a skip stays.";
    trackDownvotes = "Whether to store the segments that you voted down.";
    trackDownvotesInPrivate = "The same as `trackDownvotes` in private windows.";
    trackViewCount = "Whether to tell the server which segments you skipped, without who you are.";
    trackViewCountInPrivate = "The same as `trackViewCount` in private windows.";
  };
}
