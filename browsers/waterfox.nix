{
  name = "Waterfox";
  engine = "firefox";
  package =
    { pkgs, ... }:
    pkgs.wrapFirefox (pkgs.callPackage ../packages/waterfox.nix { }) {
      extraPolicies.DisableAppUpdate = true;
    };
  linuxOnly = true;
  source = { package, ... }: { firefox = "${package}/lib/${package.unwrapped.libName}"; };
  policyDir = "waterfox/policies";
}
