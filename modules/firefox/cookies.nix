{ config, lib, ... }:
let
  inherit (config) cookies;
  inherit (lib) mkIf mkOption types;
  behavior =
    if cookies.default == "block" then
      "reject"
    else
      {
        block = "reject-foreign";
        off = "accept";
        partition = "partition-foreign";
      }
      .${toString config.thirdPartyCookies} or null;
  isSet = websites: mkIf (websites != [ ]) websites;
in
{
  imports = [
    (lib.modules.importApply ../common/cookies.nix {
      note = ''
        `session-only` sets `policies.SanitizeOnShutdown`, which then also decides about other data,
        such as the history: what is not set there stays when the browser exits. `allow` can be
        changed in the browser, until it starts again.
      '';
      sessionNote = ''
        Cookies come back if the browser opens the last session again, as Zen does and others with
        `startup = "last-session"`.
      '';
    })
  ];

  # Inside the types, where `policies = lib.mkDefault { … }` does not lose to it
  options = {
    thirdPartyCookies = mkOption {
      type = types.nullOr (
        types.enum [
          "block"
          "off"
          "partition"
        ]
      );
      default = null;
      description = ''
        Whether to block third-party cookies. `partition` keeps them apart for each website that they
        are used on, `off` blocks none. It cannot be changed in the browser.
      '';
    };
    policies = mkOption {
      type = types.submodule {
        config = {
          Cookies = mkIf (behavior != null || cookies.allow ++ cookies.block ++ cookies.sessionOnly != [ ]) {
            Behavior = mkIf (behavior != null) behavior;
            # Strict tracking protection, which LibreWolf has, would change it
            Locked = mkIf (behavior != null) true;
            Allow = isSet cookies.allow;
            Block = isSet cookies.block;
            AllowSession = isSet cookies.sessionOnly;
          };
          SanitizeOnShutdown = mkIf (cookies.default == "session-only") {
            Cookies = true;
            Exceptions = isSet cookies.allow;
          };
        };
      };
    };
    # LibreWolf turns this on
    preferences = mkOption {
      type = types.submodule {
        config."privacy.clearOnShutdown_v2.cookiesAndStorage" = mkIf (cookies.default == "allow") false;
      };
    };
  };
}
