{
  name = "KeePassXC-Browser";
  ids = {
    chromium = "oboonakemofpalcgghocfoadofidjkkk";
    firefox = "keepassxc-browser@keepassxc.org";
  };
  defaults = "background/page.js";
  object = "defaultSettings";
  # Managed storage would replace all other settings, and those of single sites
  storage = "local";
  path = [ "settings" ];
  omit = [
    "showGettingStartedGuideAlert"
    "showTroubleshootingGuideAlert"
    # A start resets one, and the other needs a permission that only its page can ask for
    "autoReconnect"
    "defaultPasswordManager"
  ];
  values = {
    afterFillSorting = [
      "sortByMatchingCredentials"
      "sortByRelevantEntry"
    ];
    afterFillSortingTotp = [
      "sortByMatchingCredentials"
      "sortByRelevantEntry"
    ];
    bannerPosition = {
      bottom = 0;
      top = 1;
    };
    checkUpdateKeePassXC = {
      never = 0;
      three-days = 3;
      week = 7;
      month = 30;
    };
    colorTheme = [
      "dark"
      "light"
      "system"
    ];
    connectionMethod = [
      "nativemessaging"
      "websocket"
    ];
    credentialSorting = [
      "sortByGroupAndTitle"
      "sortByGroupAndUsername"
      "sortByTitle"
      "sortByUsername"
    ];
  };
  descriptions = {
    afterFillSorting = "Which entry comes first after one was filled in.";
    afterFillSortingTotp = "The same for one-time codes.";
    autoCompleteUsernames = "Whether username fields list the entries.";
    autoFillAndSend = "Whether to answer login dialogs of the browser (HTTP Basic Auth).";
    autoFillRelevantCredential = "Whether to fill in the most relevant entry when the page loads.";
    autoFillSingleEntry = "Whether to fill in the entry when there is only one.";
    autoFillSingleTotp = "Whether to fill in the one-time code when there is only one.";
    autoRetrieveCredentials = "Whether to ask KeePassXC as soon as the page loads.";
    autoSubmit = "Whether to send the form after filling it in.";
    bannerPosition = "Where to offer to save a new login.";
    checkUpdateKeePassXC = "How often to look for a new version of KeePassXC.";
    clearCredentialsTimeout = "Seconds until a tab forgets the logins.";
    connectionMethod = "How to reach KeePassXC.";
    defaultGroup = "Group for new entries, `\"\"` for the one that KeePassXC uses.";
    defaultPasskeyGroup = "Group for new passkeys.";
    downloadFaviconAfterSave = "Whether KeePassXC downloads the icon of the site for a new entry.";
    passkeys = "Whether to use KeePassXC for passkeys.";
    passkeysFallback = "Whether the browser can answer when KeePassXC has no passkey.";
    redirectAllowance = "Redirects after which a sent login is still offered for saving, 11 for any number.";
    saveDomainOnly = "Whether a new entry has the domain only, not the whole address.";
    showLoginFormIcon = "Whether username fields have an icon.";
    showOTPIcon = "Whether fields for one-time codes have an icon.";
    usePredefinedSites = "Whether to use the rules for single sites that it comes with.";
    webSocketPort = "Port of KeePassXC for `websocket`.";
  };
}
