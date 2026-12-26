# The policy `AIControls` makes Firefox ignore the older `GenerativeAI` and `TranslateEnabled`
{ lib }:
let
  blocked = {
    CustomWidgets."browser.ai.control.generatedWidgets" = "blocked";
    LinkPreviewKeyPoints = {
      "browser.ai.control.linkPreviewKeyPoints" = "blocked";
      "browser.ml.linkPreview.enabled" = false;
    };
    PDFAltText = {
      "browser.ai.control.pdfjsAltText" = "blocked";
      "pdfjs.enableAltText" = false;
    };
    SidebarChatbot = {
      "browser.ai.control.sidebarChatbot" = "blocked";
      "browser.ml.chat.enabled" = false;
      "browser.ml.chat.page" = false;
    };
    SmartTabGroups = {
      "browser.ai.control.smartTabGroups" = "blocked";
      "browser.tabs.groups.smart.userEnabled" = false;
    };
    SmartWindow."browser.ai.control.smartWindow" = "blocked";
    SpeechRecognition."browser.ai.control.speechRecognition" = "blocked";
    Translations = {
      "browser.ai.control.translations" = "blocked";
      "browser.translations.enable" = false;
    };
  };

  expand =
    policies:
    let
      generative = policies.GenerativeAI or { };
      valueOf = value: { Value = if value then "available" else "blocked"; };
      older =
        lib.mapAttrs (_: value: valueOf value // lib.filterAttrs (name: _: name == "Locked") generative) (
          lib.filterAttrs (_: value: value != null) {
            LinkPreviewKeyPoints = generative.LinkPreviews or generative.Enabled or null;
            SidebarChatbot = generative.Chatbot or generative.Enabled or null;
            SmartTabGroups = generative.TabGroups or generative.Enabled or null;
            SmartWindow = generative.SmartWindow or generative.Enabled or null;
          }
        )
        // lib.optionalAttrs (policies ? TranslateEnabled) {
          Translations = valueOf policies.TranslateEnabled // {
            Locked = true;
          };
        };
      controls = lib.recursiveUpdate older (policies.AIControls or { });
      features =
        controls
        // lib.optionalAttrs (controls ? Default) (
          lib.mapAttrs (feature: _: lib.recursiveUpdate controls.Default (controls.${feature} or { })) blocked
        );
    in
    policies
    // lib.optionalAttrs (controls != { }) {
      # A feature that is turned on does not keep the lock of an earlier policy
      AIControls = lib.mapAttrs (
        _: feature: lib.optionalAttrs (feature.Value or null == "available") { Locked = false; } // feature
      ) features;
    };
in
{
  inherit blocked;

  # Later policies go before earlier ones. `used` is whether others have `AIControls` already
  mergePolicies =
    used: policies:
    lib.foldl' lib.recursiveUpdate { } (
      if used || lib.any (policies: policies ? AIControls) policies then map expand policies else policies
    );
}
