{
  name = "Decentraleyes";
  ids = {
    chromium = "ldpochfccmkkmhdbclfhpagapcfdljkj";
    firefox = "jid1-BoFifL9Vbdl2zQ@jetpack";
  };
  defaults = "code/data/setting/defaults.js";
  object = "defaults";
  storage = "local";
  omit = [
    "enforceStaging"
    "showReleaseNotes"
    "xhrTestDomain"
  ];
  descriptions = {
    blockMissing = "Whether to block files that it does not have.";
    disablePrefetch = "Whether to stop the browser from connecting ahead of time.";
    showIconBadge = "Whether the toolbar button counts replaced files.";
    stripMetadata = "Whether to remove cookies and the like from requests that are let through.";
    whitelistedDomains = "Sites on which it is off, such as `{ \"example.org\" = true; }`.";
  };
}
