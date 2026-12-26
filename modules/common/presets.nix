{ id, vendors }:
{ config, lib, ... }:
let
  presets = {
    "ai.enable" = {
      description = "Whether to have AI features.";
      notes.microsoft-edge = "Parts of Copilot have no policy and stay.";
      # These are built without AI features or keep them off
      except = [
        "brave-origin"
        "helium"
        "ungoogled-chromium"
        "vivaldi"
      ];
      chromium.policies = {
        AIModeSettings = "off";
        AutofillGenAiSettings = "off";
        AutomatedPasswordChangeSettings = "off";
        BuiltInAIAPIsEnabled = false;
        ChromeSuggestionsSettings = "off";
        CreateThemesSettings = "off";
        DevToolsGenAiSettings = "off";
        GeminiSettings = "off";
        GenAILocalFoundationalModelSettings = "off";
        HelpMeWriteSettings = "off";
        SearchContentSharingSettings = "off";
        TabCompareSettings = "off";
        ThirdPartyAiChatSettings = "off";
        TryOnYouSettings = "off";
        VoiceTypingSettings = "off";
      };
      brave.policies = {
        BraveAIChatEnabled = false;
        BraveLocalAIEnabled = false;
      };
      edge.policies = {
        AIGenThemesEnabled = false;
        BlueprintGWAAvailability = "unavailable";
        BuiltInAIAPIsEnabled = false;
        ComposeInlineEnabled = false;
        CopilotAddressBarSuggestionsEnabled = false;
        CopilotCoworkToolActionsEnabled = false;
        CopilotNewTabPageEnabled = false;
        CopilotPageContext = false;
        EdgeEntraCopilotPageContext = false;
        EdgeHistoryAISearchEnabled = false;
        GenAILocalFoundationalModelSettings = "block";
        Microsoft365CopilotChatIconEnabled = false;
        RemixAvailability = "off";
        ShareBrowsingHistoryWithCopilotSearchAllowed = false;
      };
    };

    telemetry = {
      description = "Whether to send usage data and crash reports.";
      notes = {
        microsoft-edge = "On Linux, this only stops personalization: Edge has no policy for the rest.";
        vivaldi = "Vivaldi's daily ping cannot be turned off.";
      };
      except = [ "ungoogled-chromium" ];
      chromium.policies = {
        MetricsReportingEnabled = false;
        UrlKeyedAnonymizedDataCollectionEnabled = false;
      };
      brave.policies = {
        BraveP3AEnabled = false;
        BraveStatsPingEnabled = false;
        BraveWebDiscoveryEnabled = false;
      };
      edge.policies = {
        DiagnosticData = "off";
        PersonalizationReportingEnabled = false;
      };
      vivaldi.localState."vivaldi.CrashReportingConsentGranted" = false;
    };

    web3 = {
      description = "Whether to have Brave Wallet, Brave Rewards and blockchain domains.";
      except = [ "brave-origin" ];
      brave = {
        policies = {
          BraveRewardsDisabled = true;
          BraveWalletDisabled = true;
        };
        localState = {
          "brave.ens.offchain_resolve_method" = "off";
          "brave.ens.resolve_method" = "off";
          "brave.sns.resolve_method" = "off";
          "brave.unstoppable_domains.resolve_method" = "off";
        };
      };
    };
  };

  overruled = {
    AutofillGenAiSettings."autofill.personal_context.find_and_fill_with_gemini_settings" = 2;
    AutomatedPasswordChangeSettings = {
      automated_password_change_enabled = false;
      "optimization_guide.password_change_submission_setting_state" = 2;
    };
    BraveLocalAIEnabled = {
      "brave.history_embeddings_enabled" = false;
      "brave.local_ai.on_device_speech_model_enabled" = false;
    };
    BraveP3AEnabled."brave.p3a.enabled" = false;
    BraveStatsPingEnabled."brave.stats.reporting_enabled" = false;
    BraveWebDiscoveryEnabled."brave.web_discovery_enabled" = false;
    ChromeSuggestionsSettings = {
      "contextual_cueing.chrome_suggestions_settings" = 1;
      "optimization_guide.contextual_cueing_setting_state" = 2;
    };
    CreateThemesSettings."optimization_guide.wallpaper_search_setting_state" = 2;
    GeminiSettings = {
      AutofillGenAiSettings = 2;
      "autofill.personal_context.find_and_fill_with_gemini_settings" = 2;
      "browser.gemini_settings" = 1;
    };
    HelpMeWriteSettings."optimization_guide.compose_setting_state" = 2;
    MetricsReportingEnabled = {
      "helium.crash_reporting.mode" = -1;
      "user_experience_metrics.reporting_enabled" = false;
    };
    SearchContentSharingSettings = {
      SmartTabSharingSettings = 1;
      "contextual_tasks.smart_tab_sharing_settings" = 1;
    };
    UrlKeyedAnonymizedDataCollectionEnabled."url_keyed_anonymized_data_collection.enabled" = false;
  };

  isOn =
    key: off:
    lib.any
      (
        set:
        !lib.elem (set.${key} or null) [
          null
          off
        ]
      )
      (
        [
          config.policies
          config.localState
          config.extraPolicies
          config.extraLocalState
        ]
        ++ lib.concatMap (settings: [
          settings.preferences
          settings.extraPreferences
        ]) ([ config ] ++ lib.attrValues config.profileSettings)
      );

  # Weaker than `mkDefault`, stronger than the default of an option
  turnOff = lib.mapAttrs (
    key: value:
    lib.mkIf (!lib.any lib.id (lib.mapAttrsToList isOn (overruled.${key} or { }))) (
      lib.mkOverride 1250 value
    )
  );

  mkPreset =
    name: preset:
    let
      path = lib.splitString "." name;
      settings = lib.attrValues (lib.filterAttrs (part: _: lib.elem part (vendors ++ [ id ])) preset);
    in
    lib.optional (settings != [ ] && !lib.elem id preset.except) {
      options =
        lib.setAttrByPath path (
          lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = lib.concatStringsSep " " (
              [
                preset.description
                "`false` turns off what you do not set yourself, `true` changes nothing."
              ]
              ++ lib.optional (preset ? notes.${id}) preset.notes.${id}
            );
          }
        )
        # Inside the type, where `policies = lib.mkDefault { … }` does not replace it
        // lib.genAttrs [ "policies" "localState" ] (
          set:
          lib.mkOption {
            type = lib.types.submodule {
              config = lib.mkIf (!lib.getAttrFromPath path config) (
                lib.mkMerge (map (part: turnOff (part.${set} or { })) settings)
              );
            };
          }
        );
    };
in
{
  imports = lib.concatLists (lib.mapAttrsToList mkPreset presets);
}
