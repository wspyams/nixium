{
  name = "Google Chrome Dev";
  variantOf = "google-chrome";
  package =
    { pkgs, sources }:
    pkgs.callPackage "${sources.browser-previews}/google-chrome" { channel = "dev"; };
  linuxOnly = true;
  source = { package, ... }: { chromium = package.version; };
  linuxDir = "google-chrome-unstable";
  darwinDir = "Google/Chrome Dev";
  bundleId = "com.google.Chrome.dev";
  policyDir = "opt/chrome/policies";
  # Google Chrome on Linux reads extension files only from system directories
  userExtensions = false;
}
