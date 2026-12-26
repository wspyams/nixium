{
  name = "Firefox Developer Edition";
  engine = "firefox";
  package = { pkgs, ... }: pkgs.firefox-devedition;
  source = { package, ... }: { firefox = "${package}/lib/firefox-devedition"; };
  policyDir = "firefox/policies";
}
