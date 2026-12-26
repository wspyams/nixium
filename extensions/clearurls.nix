{
  name = "ClearURLs";
  ids.firefox = "{74145f27-f039-47ce-a470-a662b129930a}";
  defaults = "core_js/storage.js";
  object = "storage";
  storage = "local";
  # Counters, downloaded rules, and lists that it stores as text
  omit = [
    "ClearURLsData"
    "cleanedCounter"
    "dataHash"
    "hashStatus"
    "log"
    "pingRequestTypes"
    "totalCounter"
    "types"
    "watchDogErrorCount"
  ];
  descriptions = {
    badgedStatus = "Whether the toolbar button counts what was removed.";
    badged_color = "Color of the badge.";
    contextMenuEnabled = "Whether the context menu can copy a clean link.";
    domainBlocking = "Whether to block the domains in the rules.";
    eTagFiltering = "Whether to remove ETags, which can identify you.";
    globalStatus = "Whether ClearURLs changes anything.";
    hashURL = "Address of the checksum of the rules.";
    historyListenerEnabled = "Whether to clean addresses that a page changes by itself.";
    localHostsSkipping = "Whether to leave addresses in your own network alone.";
    logLimit = "How many entries the log keeps.";
    loggingStatus = "Whether to keep a log.";
    pingBlocking = "Whether to stop links from reporting clicks.";
    referralMarketing = "Whether to keep what gives others a commission.";
    ruleURL = "Address of the rules. `hashURL` has to fit it.";
    statisticsStatus = "Whether to count what was removed.";
  };
}
