{
  name = "uBlock Origin Lite";
  ids.chromium = "ddkjiahejlhfcafbddmgiahcphecmpfh";
  instead = "ublock-origin";
  repository = "uBlockOrigin/uBOL-home";
  tag = "{version}";
  schema = "chromium/managed_storage.json";
  storage = "managed";
  values.defaultFiltering = [
    "none"
    "basic"
    "optimal"
    "complete"
  ];
  descriptions = {
    defaultFiltering = "How much to block on sites without a mode of their own.";
    disabledFeatures = "Parts of the interface to turn off, such as `\"dashboard\"`.";
    disableFirstRunPage = "Whether to skip the page that opens after the installation.";
    noFiltering = "Domains on which nothing is blocked.";
    popupBlockMode = "Whether to block pop-ups.";
    rulesets = ''
      Filter lists to change, by name: `+` in front turns one on, `-` turns it off and `-*` turns off
      all that are not on by default.
    '';
    showBlockedCount = "Whether the toolbar button counts what was blocked.";
    strictBlockMode = "Whether to also block whole pages.";
  };
}
