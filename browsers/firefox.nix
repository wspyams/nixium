{
  name = "Firefox";
  engine = "firefox";
  package = { pkgs, ... }: pkgs.firefox;
  source = { package, ... }: { firefox = "${package}/lib/firefox"; };
  policyDir = "firefox/policies";
}
