{ config, lib, ... }:
let
  inherit (lib) mkIf mkOption types;
  cfg = config.search;

  nameOf = engine: cfg.engines.${engine}.name or engine;
  mkDefaultEngine =
    where:
    mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "DuckDuckGo";
      description = ''
        The search engine ${where}: one of `search.engines`, or the name of one that the browser has.
        Another one that you choose in the browser lasts until it starts again.
      '';
    };
in
{
  imports = [
    (lib.modules.importApply ../common/search.nix {
      keyword = types.str;
      replaces = " An engine of your own with this name is replaced for good.";
      engineOptions.icon = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "https://nixos.org/favicon.ico";
        description = "The address of the icon, which can be a `data:` address.";
      };
    })
  ];

  options = {
    search = {
      default = mkDefaultEngine "of the address bar";
      privateDefault = mkDefaultEngine "in private windows";
      hidden = mkOption {
        type = types.listOf types.str;
        default = [ ];
        example = [ "Bing" ];
        description = ''
          Names of search engines of the browser to hide. They stay hidden when you remove them here,
          until you restore the default search engines in the settings.
        '';
      };
    };

    # Inside the type, where `policies = lib.mkDefault { … }` does not lose to it
    policies = mkOption {
      type = types.submodule {
        config.SearchEngines = {
          Add = mkIf (cfg.engines != { }) (
            lib.mapAttrsToList (
              _: engine:
              {
                Name = engine.name;
                Alias = engine.keyword;
                URLTemplate = engine.url;
              }
              // lib.optionalAttrs (engine.suggestUrl != null) { SuggestURLTemplate = engine.suggestUrl; }
              // lib.optionalAttrs (engine.icon != null) { IconURL = engine.icon; }
            ) cfg.engines
          );
          Default = mkIf (cfg.default != null) (nameOf cfg.default);
          DefaultPrivate = mkIf (cfg.privateDefault != null) (nameOf cfg.privateDefault);
          Remove = mkIf (cfg.hidden != [ ]) cfg.hidden;
        };
      };
    };
  };
}
