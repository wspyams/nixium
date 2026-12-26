{ config, lib, ... }:
let
  inherit (config) cookies;
  origin = import ../common/origin.nix { inherit lib; };

  # Without the wildcard, a pattern leaves out the subdomains. An address has none
  toPattern =
    website:
    if (origin.parse website).isAddress then
      website
    else
      lib.replaceStrings [ "://" ] [ "://[*.]" ] website;
  toPatterns = websites: lib.mkIf (websites != [ ]) (map toPattern websites);
in
{
  imports = [
    (lib.modules.importApply ../common/cookies.nix {
      note = "It cannot be changed in the browser.";
    })
  ];

  # Inside the type, where `policies = lib.mkDefault { … }` does not lose to it
  options.policies = lib.mkOption {
    type = lib.types.submodule {
      config = {
        DefaultCookiesSetting = lib.mkIf (cookies.default != null) cookies.default;
        CookiesAllowedForUrls = toPatterns cookies.allow;
        CookiesBlockedForUrls = toPatterns cookies.block;
        CookiesSessionOnlyForUrls = toPatterns cookies.sessionOnly;
      };
    };
  };
}
