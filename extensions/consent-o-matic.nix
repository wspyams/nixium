{
  name = "Consent-O-Matic";
  ids = {
    chromium = "mdjildafknihdffpkfmmpnpoiajfjnjd";
    firefox = "gdpr@cavi.au.dk";
  };
  repository = "cavi-au/Consent-O-Matic";
  defaults = "Extension/GDPRConfig.js";
  object = "GDPRConfig.defaultValues";
  storage = "sync";
  path = [ "consentValues" ];
  descriptions = {
    A = "Whether to allow preferences and functionality.";
    B = "Whether to allow performance measurements and analytics.";
    D = "Whether to allow storing information on your device.";
    E = "Whether to allow choosing content for you, and reports about it.";
    F = "Whether to allow choosing advertisements for you, and reports about them.";
    X = "Whether to allow all other purposes.";
  };
}
