{
  name = "LibreWolf";
  engine = "firefox";
  package = { pkgs, ... }: pkgs.librewolf;
  source = { package, ... }: { firefox = "${package}/lib/librewolf"; };
  policyDir = "librewolf/policies";
}
