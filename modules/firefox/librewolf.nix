{ lib }:
let
  inherit (import ./ai-controls.nix { inherit lib; }) blocked;
in
lib.mapAttrs' (feature: lib.nameValuePair "AIControls.${feature}") blocked
// {
  "AIControls.Translations" = {
    "browser.ai.control.translations" = "available";
    "browser.translations.enable" = true;
  };
  DontCheckDefaultBrowser."browser.shell.checkDefaultBrowser" = false;
  EncryptedMediaExtensions."media.eme.enabled" = false;
  "FirefoxHome.Highlights"."browser.newtabpage.activity-stream.feeds.section.highlights" = false;
  "FirefoxHome.SponsoredStories"."browser.newtabpage.activity-stream.showSponsored" = false;
  "FirefoxHome.SponsoredTopSites"."browser.newtabpage.activity-stream.showSponsoredTopSites" = false;
  "FirefoxHome.Stories"."browser.newtabpage.activity-stream.feeds.section.topstories" = false;
  "FirefoxHome.TopSites"."browser.newtabpage.activity-stream.feeds.topsites" = false;
  "FirefoxHome.Weather" = {
    "browser.newtabpage.activity-stream.showWeather" = false;
    "browser.newtabpage.activity-stream.widgets.weather.enabled" = false;
  };
  HttpsOnlyMode."dom.security.https_only_mode" = true;
  LocalNetworkAccess = {
    "network.lna.block_trackers" = true;
    "network.lna.blocking" = true;
    "network.lna.enabled" = true;
  };
  OverridePostUpdatePage."startup.homepage_override_url" = "";
  "UserMessaging.MoreFromMozilla"."browser.preferences.moreFromMozilla" = false;
  "UserMessaging.SkipOnboarding"."browser.aboutwelcome.enabled" = false;
}
