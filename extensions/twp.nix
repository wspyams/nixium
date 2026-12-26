{
  name = "Translate Web Pages";
  ids.firefox = "{036a55b4-5e72-4d05-a06c-cba2dfcc134a}";
  defaults = "lib/config.js";
  object = "defaultConfig";
  storage = "local";
  omit = [
    "addPaddingToPage"
    "autoTranslateWhenClickingALink"
    "customServices"
    "expandPanelTranslateSelectedText"
    "hotkeys"
    "popupMobileKeepOnScren"
    "popupMobilePosition"
    "popupPanelSection"
    "proxyServers"
    "showMobilePopupOnDesktop"
    "showReleaseNotes"
    "targetLanguages"
    "translateTag_pre"
    "uiLanguage"
    "useAlternativeService"
    "whenShowMobilePopup"
  ];
  types = {
    alwaysTranslateLangs = "strings";
    alwaysTranslateSites = "strings";
    langsToTranslateWhenHovering = "strings";
    neverTranslateLangs = "strings";
    neverTranslateSites = "strings";
    sitesToTranslateWhenHovering = "strings";
  };
  values = {
    darkMode = [
      "auto"
      "no"
      "yes"
    ];
    dontShowIfIsNotValidText = [
      "no"
      "yes"
    ];
    dontShowIfPageLangIsTargetLang = [
      "no"
      "yes"
    ];
    dontShowIfPageLangIsUnknown = [
      "no"
      "yes"
    ];
    dontShowIfSelectedTextIsTargetLang = [
      "no"
      "yes"
    ];
    dontShowIfSelectedTextIsUnknown = [
      "no"
      "yes"
    ];
    dontSortResults = [
      "no"
      "yes"
    ];
    enableDiskCache = [
      "no"
      "yes"
    ];
    enableIframePageTranslation = [
      "no"
      "yes"
    ];
    pageTranslatorService = [
      "bing"
      "google"
      "yandex"
    ];
    popupBlueWhenSiteIsTranslated = [
      "no"
      "yes"
    ];
    showButtonInTheAddressBar = [
      "no"
      "yes"
    ];
    showOriginalTextWhenHovering = [
      "no"
      "yes"
    ];
    showTranslatePageContextMenu = [
      "no"
      "yes"
    ];
    showTranslateSelectedButton = [
      "no"
      "yes"
    ];
    showTranslateSelectedContextMenu = [
      "no"
      "yes"
    ];
    textToSpeechService = [
      "bing"
      "google"
    ];
    textTranslatorService = [
      "bing"
      "deepl"
      "google"
      "yandex"
    ];
    translateClickingOnce = [
      "no"
      "yes"
    ];
    translateDynamicallyCreatedContent = [
      "no"
      "yes"
    ];
    translateSelectedWhenPressTwice = [
      "no"
      "yes"
    ];
    translateTextOverMouseWhenPressTwice = [
      "no"
      "yes"
    ];
    useOldPopup = [
      "no"
      "yes"
    ];
  };
  descriptions = {
    alwaysTranslateLangs = "Languages that are always translated, such as `\"de\"`.";
    alwaysTranslateSites = "Sites that are always translated.";
    neverTranslateLangs = "Languages that are never translated, such as `\"de\"`.";
    neverTranslateSites = "Sites that are never translated.";
    translateDynamicallyCreatedContent = "Whether to translate what a page adds later.";
    ttsSpeed = "Speed of the voice, 1 for normal.";
    ttsVolume = "Volume of the voice, up to 1.";
  };
}
