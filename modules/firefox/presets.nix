{ lib, specs }:
let
  inherit (import ./ai-controls.nix { inherit lib; }) blocked;
in
{
  presets = {
    "ai.enable" = {
      description = "Whether to have AI features, which include translations.";
      except = [ ];
      firefox.presetPolicies.AIControls = lib.mapAttrs (_: _: {
        Value = "blocked";
        Locked = true;
      }) (lib.intersectAttrs specs.policies.AIControls.options blocked);
      floorp.preferences = {
        "floorp.mcp.enabled" = false;
        "floorp.os.enabled" = false;
      };
      waterfox.preferences."waterfox.search.disableAIFeatures" = true;
    };

    promotions = {
      description = "Whether to have advertisements and announcements of the project behind the browser.";
      except = [ ];
      floorp.preferences = {
        "floorp.notifications.enabled" = false;
        "floorp.releaseNotes.choiceConfirmed" = true;
        "floorp.releaseNotes.mode" = "disabled";
      };
      waterfox.preferences."waterfox.blocker.allowSearchPartnerAds" = false;
    };

    telemetry = {
      description = "Whether to send usage data and crash reports, and to take part in studies.";
      # They are built without telemetry
      except = [
        "librewolf"
        "waterfox"
        "zen"
      ];
      firefox = {
        presetPolicies = {
          DisableFirefoxStudies = true;
          DisableTelemetry = true;
        };
        preferences."browser.crashReports.unsubmittedCheck.autoSubmit2" = false;
      };
      floorp.preferences."floorp.experiments.participationPolicy" = "never";
    };
  };

  overruled = {
    DisableFirefoxStudies = {
      "app.normandy.enabled" = false;
      "app.shield.optoutstudies.enabled" = false;
      "browser.newtabpage.activity-stream.asrouter.userprefs.cfr.addons" = false;
      "browser.newtabpage.activity-stream.asrouter.userprefs.cfr.features" = false;
    };
    DisableTelemetry = {
      "datareporting.healthreport.uploadEnabled" = false;
      "datareporting.policy.dataSubmissionEnabled" = false;
      "datareporting.usage.uploadEnabled" = false;
      "toolkit.telemetry.archive.enabled" = false;
    };
  }
  //
    lib.concatMapAttrs
      (
        feature: preferences:
        lib.genAttrs [ "AIControls.${feature}.Value" "AIControls.${feature}.Locked" ] (_: preferences)
      )
      (
        lib.recursiveUpdate blocked {
          LinkPreviewKeyPoints."browser.ml.linkPreview.optin" = false;
          SmartWindow."browser.smartwindow.enabled" = false;
          Translations."browser.translations.automaticallyPopup" = false;
        }
      );
}
