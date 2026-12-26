{
  name = "SingleFile";
  ids = {
    chromium = "mpiodijhokgodhhofbcjdecpffjipkle";
    firefox = "{531906d3-e22f-4a6c-a102-8057b88a1a63}";
  };
  repository = "gildas-lormeau/SingleFile";
  defaults = "src/core/bg/config.js";
  object = "DEFAULT_CONFIG";
  storage = "local";
  path = [ "profile___Default_Settings__" ];
  fixed.local = {
    # It can also keep its settings in `sync`
    sync = false;
    # Without these, its first start takes the settings for old ones
    profile___Default_Settings__ = {
      _migratedDeferredContentOptions = true;
      _migratedTemplateFormat = true;
    };
  };
  note = ''
    With any of these, it reads all of its settings from the `local` storage. What you changed yourself
    while it kept them in the `sync` one no longer applies.
  '';
  # Places to upload to, which need an account, and things that are not on its options page
  omit = [
    "S3Bucket"
    "S3Domain"
    "S3Region"
    "_migratedDeferredContentOptions"
    "_migratedTemplateFormat"
    "acceptHeaders"
    "addProof"
    "embeddedScript"
    "extractDataFromPage"
    "forceWebAuthFlow"
    "proofCalendarUrls"
    "proofMethod"
    "readMaffMetadata"
    "saveFilenameTemplateData"
    "saveToDropbox"
    "saveToGDrive"
    "saveToGitHub"
    "githubBranch"
    "githubRepository"
    "githubUser"
    "saveToRestFormApi"
    "saveToRestFormApiFileFieldName"
    "saveToRestFormApiUrl"
    "saveToRestFormApiUrlFieldName"
    "saveToS3"
    "saveWithCompanion"
    "saveWithMCP"
    "saveWithWebDAV"
    "mcpServerUrl"
    "webDAVURL"
    "webDAVUser"
    "sharePage"
    # These need permissions that only its options page can ask for
    "allowedBookmarkFolders"
    "autoSaveExternalSave"
    "ignoredBookmarkFolders"
    "passReferrerOnError"
    "replaceBookmarkURL"
    "saveCreatedBookmarks"
    "saveToClipboard"
  ];
  values = {
    archivePageTransitions = [
      "auto"
      "fade"
      "none"
    ];
    defaultEditorMode = [
      "cut"
      "cut-external"
      "edit"
      "format"
      "normal"
    ];
    filenameConflictAction = [
      "overwrite"
      "prompt"
      "skip"
      "uniquify"
    ];
    filenameMaxLengthUnit = [
      "bytes"
      "chars"
    ];
  };
  descriptions = {
    autoClose = "Whether to close the tab after saving.";
    autoSaveDelay = "Seconds to wait after the page loaded, for `autoSaveLoad`.";
    autoSaveDiscard = "Whether to save a page when its tab is unloaded.";
    autoSaveLoad = "Whether to save pages when they load, in tabs with automatic saving.";
    autoSaveRepeatDelay = "Seconds between saves, for `autoSaveRepeat`.";
    compressContent = "Whether to save a file that is also a ZIP archive.";
    confirmFilename = "Whether to ask for the name of the file.";
    contentWidth = "Width of the text in the editor, in `em`.";
    customStylesheet = "CSS to add to saved pages.";
    defaultEditorMode = "What the editor starts with.";
    delayBeforeProcessing = "Milliseconds to wait before saving.";
    displayInfobar = "Whether a saved page has a button that tells where it is from.";
    filenameConflictAction = "What to do when the file is already there.";
    filenameMaxLength = "How long the name of the file can be.";
    filenameTemplate = "Name of the file, with variables such as `{page-title}`.";
    imageReductionFactor = "How many times smaller images get.";
    infobarTemplate = "Text of that button.";
    loadDeferredContent = "Whether to also save images that load while you scroll.";
    loadDeferredContentMaxIdleTime = "Milliseconds to wait for them.";
    maxResourceSize = "Largest size of a file in MB, if `maxResourceSizeEnabled` is on.";
    networkTimeout = "Milliseconds after which a file is left out, 0 for never.";
    removedElementsSelector = "CSS selector of elements to leave out.";
    resolveLinks = "Whether links in the page have their whole address.";
    saveOriginalURLs = "Whether to note where files came from.";
    saveRawPage = "Whether to save the page as the server sent it.";
    selfExtractingArchive = "Whether that archive opens by itself in a browser.";
    userScriptEnabled = "Whether scripts of other extensions can take part in saving.";
    warnUnsavedPage = "Whether the editor warns before you lose changes.";
  };
}
