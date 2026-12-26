{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkIf mkOption types;
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
  cfg = config.search;

  default = lib.optionalAttrs (cfg.default != null) (
    let
      engine = cfg.engines.${cfg.default};
    in
    {
      DefaultSearchProviderEnabled = true;
      DefaultSearchProviderKeyword = engine.keyword;
      DefaultSearchProviderName = engine.name;
      DefaultSearchProviderSearchURL = engine.url;
      # Always set, so that it does not come from the engine in another file
      DefaultSearchProviderSuggestURL = if engine.suggestUrl == null then "" else engine.suggestUrl;
    }
  );
  others = lib.filterAttrs (name: _: name != cfg.default) cfg.engines;
in
{
  imports = [
    (lib.modules.importApply ../common/search.nix {
      # The browser ignores others
      keyword = types.strMatching "[^@[:space:]][^[:space:]]*";
      suggestions = " Only the default engine has suggestions.";
    })
  ];

  options = {
    search.default = mkOption {
      type = types.nullOr (types.enum (lib.attrNames cfg.engines));
      default = null;
      example = "nix";
      description = ''
        The search engine of the address bar, one of `search.engines`. ${
          if isDarwin then
            "It cannot be changed in the browser."
          else
            "Another one that you choose in the browser lasts until it starts again."
        }
      '';
    };

    # Inside the type, where `policies = lib.mkDefault { … }` does not lose to it
    policies = mkOption {
      type = types.submodule {
        config = lib.mkMerge [
          (mkIf (others != { }) {
            SiteSearchSettings = lib.mapAttrsToList (_: engine: {
              inherit (engine) name url;
              shortcut = engine.keyword;
              allow_user_override = true;
            }) others;
          })
          (mkIf isDarwin default)
        ];
      };
    };

    # As a policy that cannot be changed, the engine would stay in the profile once it is gone
    recommendedPolicies = mkOption {
      type = types.attrsOf types.anything;
      internal = true;
      readOnly = true;
      description = "Policies that can be changed in the browser.";
    };
  };

  config.recommendedPolicies = lib.optionalAttrs (!isDarwin) default;
}
