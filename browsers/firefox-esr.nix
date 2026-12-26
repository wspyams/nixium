{
  name = "Firefox ESR";
  engine = "firefox";
  package = { pkgs, ... }: pkgs.firefox-esr;
  source = { package, ... }: { firefox = "${package}/lib/firefox"; };
  policyDir = "firefox/policies";
}
