{
  name = "Google Chrome Beta";
  variantOf = "google-chrome";
  package =
    { pkgs, sources }:
    pkgs.callPackage "${sources.browser-previews}/google-chrome" { channel = "beta"; };
  linuxOnly = true;
  source = { package, ... }: { chromium = package.version; };
  linuxDir = "google-chrome-beta";
  darwinDir = "Google/Chrome Beta";
  bundleId = "com.google.Chrome.beta";
  policyDir = "opt/chrome/policies";
  userExtensions = false;
}
