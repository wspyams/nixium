{
  checks,
  formats,
  lib,
  testers,
}:
let
  json = formats.json { };

  evaluate =
    settings:
    lib.mapAttrs (
      _: browser: browser.allPolicies // lib.filterAttrs (_: value: value != null) browser.localState
    ) (lib.intersectAttrs settings (checks.evaluate settings));

  ai = evaluate {
    brave.ai.enable = false;
    microsoft-edge.ai.enable = false;
    google-chrome.ai = {
      enable = false;
      wallpapers = "on";
      writing = "off";
    };
  };
in
testers.testEqualContents {
  assertion = "Presets turn off what you do not set yourself";
  expected = json.generate "expected.json" {
    brave = {
      BraveP3AEnabled = false;
      BraveRewardsDisabled = true;
      BraveStatsPingEnabled = false;
      BraveWalletDisabled = true;
      BraveWebDiscoveryEnabled = false;
      MetricsReportingEnabled = false;
      UrlKeyedAnonymizedDataCollectionEnabled = false;
      "brave.ens.offchain_resolve_method" = 1;
      "brave.ens.resolve_method" = 1;
      "brave.sns.resolve_method" = 1;
      "brave.unstoppable_domains.resolve_method" = 1;
    };
    brave-origin = {
      BraveP3AEnabled = true;
      BraveStatsPingEnabled = true;
      MetricsReportingEnabled = true;
      UrlKeyedAnonymizedDataCollectionEnabled = true;
    };
    google-chrome.HelpMeWriteSettings = 2;
    helium = {
      MetricsReportingEnabled = false;
      "helium.crash_reporting.mode" = -1;
    };
    microsoft-edge = {
      DiagnosticData = 0;
      PersonalizationReportingEnabled = false;
      SpellcheckEnabled = false;
    };
    vivaldi = {
      MetricsReportingEnabled = false;
      UrlKeyedAnonymizedDataCollectionEnabled = false;
      "vivaldi.CrashReportingConsentGranted" = false;
    };
  };
  actual = json.generate "actual.json" (
    evaluate {
      brave = {
        telemetry = false;
        web3 = false;
      };
      brave-origin = {
        telemetry = false;
        metrics = true;
        policies.BraveP3A = true;
        policies.BraveStatsPingEnabled = lib.mkDefault true;
        extraPolicies.UrlKeyedAnonymizedDataCollectionEnabled = true;
        preferences."brave.web_discovery_enabled" = true;
      };
      helium = {
        telemetry = false;
        crashReports = "off";
        profileSettings."Profile 1".preferences."url_keyed_anonymized_data_collection.enabled" = true;
      };
      microsoft-edge = {
        telemetry = false;
        policies = lib.mkDefault { SpellcheckEnabled = false; };
      };
      vivaldi.telemetry = false;
    }
    // {
      # Fails when `data/` no longer has one of the AI policies
      google-chrome = lib.deepSeq ai (
        lib.intersectAttrs {
          CreateThemesSettings = null;
          HelpMeWriteSettings = null;
        } ai.google-chrome
      );
    }
  );
}
