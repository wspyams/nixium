# What a manual or a search lists, and that the options which it leaves out work like the others
{ checks, lib }:
let
  inherit (checks.evaluateWith { } { }) options;
  names = map (option: option.loc) (
    lib.filter (option: option.visible && !option.internal) (lib.optionAttrSetToDocList options)
  );
  listed = path: lib.filter (loc: lib.take (lib.length path) loc == path) names;
  below = path: lib.length (lib.filter (loc: lib.length loc > lib.length path) (listed path));
  nixium =
    path:
    [
      "programs"
      "nixium"
    ]
    ++ path;

  fails = settings: !(builtins.tryEval (builtins.toJSON (get (checks.evaluate settings)))).success;
  get = config: {
    inherit (config.firefox-beta) allPolicies;
    helium = config.helium.profileSettings;
  };
in
checks.compare {
  "variants and profiles are single entries" = {
    expr =
      map
        (path: {
          listed = lib.elem (nixium path) names;
          below = below (nixium path);
        })
        [
          [ "brave-origin" ]
          [ "firefox-nightly" ]
          [
            "helium"
            "profileSettings"
          ]
          [
            "firefox"
            "profileSettings"
          ]
        ];
    expected = lib.replicate 4 {
      listed = true;
      below = 0;
    };
  };
  "the others list their options" = {
    expr = lib.all (path: below (nixium path) > 100) [
      [ "brave" ]
      [
        "firefox"
        "policies"
      ]
      [
        "helium"
        "preferences"
      ]
    ];
    expected = true;
  };
  "options that are not listed" = {
    expr = {
      policy =
        (checks.evaluate { firefox-beta.policies.DisableTelemetry = true; })
        .firefox-beta.allPolicies.DisableTelemetry;
      profile =
        (checks.evaluate { helium.profileSettings.Work.doNotTrack = true; })
        .helium.profileSettings.Work.doNotTrack;
      wrongPolicy = fails { firefox-beta.policies.DisableTelemetry = "yes"; };
      unknownPolicy = fails { firefox-beta.policies.DisableTelemetri = true; };
      unknownInProfile = fails { helium.profileSettings.Work.doNotTrak = true; };
    };
    expected = {
      policy = true;
      profile = true;
      wrongPolicy = true;
      unknownPolicy = true;
      unknownInProfile = true;
    };
  };
}
