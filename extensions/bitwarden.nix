{
  name = "Bitwarden";
  ids = {
    chromium = "nngceckbapebfimnlniiiahkandclblb";
    firefox = "{446900e4-71c2-419f-a6a7-df9c091e268b}";
  };
  repository = "bitwarden/clients";
  tag = "browser-v{version}";
  schema = "apps/browser/src/managed_schema.json";
  storage = "managed";
  partial = [ "environment" ];
  descriptions = {
    environment = "The server to use, if you host your own.";
    "environment.api" = "Address of the API, if it is not under `base`.";
    "environment.base" = "Address of the server. It is enough for most.";
    "environment.events" = "Address of the event server, if it is not under `base`.";
    "environment.icons" = "Address of the icon server, if it is not under `base`.";
    "environment.identity" = "Address of the identity server, if it is not under `base`.";
    "environment.notifications" = "Address of the notification server, if it is not under `base`.";
    "environment.webVault" = "Address of the web vault, if it is not under `base`.";
  };
}
