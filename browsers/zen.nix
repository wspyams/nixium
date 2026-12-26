{
  name = "Zen";
  engine = "firefox";
  package =
    { pkgs, sources }:
    let
      browser = (import "${sources.zen-browser}/default.nix" { inherit pkgs; }).beta-unwrapped;
      directory = "lib/${browser.libName}";
      wrapped = import "${sources.zen-browser}/wrap-zen.nix" pkgs.wrapFirefox browser {
        icon = "zen-browser";
        extraPoliciesFiles = [ "${browser}/${directory}/distribution/policies.json" ];
      };
    in
    # The browser reads its policies and preferences from where this file is, not a link to it
    wrapped.overrideAttrs (old: {
      buildCommand = old.buildCommand + ''
        cp --remove-destination ${browser}/${directory}/zen "$out/${directory}/zen"
      '';
    });
  linuxOnly = true;
  source = { package, ... }: { firefox = "${package}/lib/${package.unwrapped.libName}"; };
  policyDir = "zen/policies";
}
