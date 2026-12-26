{
  name = "Floorp";
  engine = "firefox";
  package =
    { pkgs, sources }:
    pkgs.wrapFirefox (pkgs.callPackage "${sources.floorp}/package.nix" { }) {
      extraPolicies.DisableAppUpdate = true;
    };
  linuxOnly = true;
  source =
    { package, ... }:
    {
      floorp = {
        directory = "${package}/lib/${package.unwrapped.libName}";
        inherit (package.unwrapped) version;
      };
    };
  policyDir = "floorp/policies";
}
