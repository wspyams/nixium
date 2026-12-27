# What a manual or a search lists, and that the options which it leaves out work like the others
{ checks, lib }:
let
  inherit (checks.evaluateWith { } { }) options;
  listed = lib.listToAttrs (
    map (option: lib.nameValuePair (lib.showOption (lib.drop 2 option.loc)) null) (
      lib.filter (option: option.visible && !option.internal) (lib.optionAttrSetToDocList options)
    )
  );
  isListed = lib.flip lib.hasAttr listed;

  accepts =
    browser: settings:
    (builtins.tryEval (
      lib.deepSeq (
        let
          config = (checks.evaluate { ${browser} = settings; }).${browser};
        in
        [
          config.allPolicies
          config.preferences
          config.profileSettings
        ]
      ) true
    )).success;
in
checks.compare {
  "what is the same is listed once" = {
    expr = lib.filter isListed [
      "chromium.policies.SyncDisabled"
      "helium.policies.SyncDisabled"
      "firefox.policies.DisableTelemetry"
      "firefox-beta.policies.DisableTelemetry"
      "zen.policies.DisableTelemetry"
    ];
    expected = [
      "chromium.policies.SyncDisabled"
      "firefox.policies.DisableTelemetry"
    ];
  };
  "what is different is listed" = {
    expr = lib.all isListed [
      "brave.policies.BraveRewardsDisabled"
      "firefox-nightly.policies.CompressionDictionaryTransportEnabled"
      "helium.enable"
      "zen.workspaces"
    ];
    expected = true;
  };
  "a profile is one entry" = {
    expr = lib.filter (lib.hasInfix ".profileSettings") (lib.attrNames listed);
    expected = [
      "chromium.profileSettings"
      "firefox.profileSettings"
    ];
  };
  "options that are not listed" = {
    expr = {
      policy = accepts "helium" { policies.SyncDisabled = true; };
      wrongPolicy = accepts "helium" { policies.SyncDisabled = "yes"; };
      unknownPolicy = accepts "helium" { policies.SyncDisable = true; };
      profile = accepts "helium" { profileSettings.Work.doNotTrack = true; };
      unknownInProfile = accepts "helium" { profileSettings.Work.doNotTrak = true; };
    };
    expected = {
      policy = true;
      wrongPolicy = false;
      unknownPolicy = false;
      profile = true;
      unknownInProfile = false;
    };
  };
}
