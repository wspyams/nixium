{
  name = "Google Chrome";
  package = { pkgs, ... }: pkgs.google-chrome;
  source = { package, ... }: { chromium = package.version; };
  linuxDir = "google-chrome";
  darwinDir = "Google/Chrome";
  bundleId = "com.google.Chrome";
  policyDir = "opt/chrome/policies";
  # Google Chrome on Linux reads extension files only from system directories
  userExtensions = false;
}
