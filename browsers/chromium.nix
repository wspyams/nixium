{
  name = "Chromium";
  package = { pkgs, ... }: pkgs.chromium;
  source = { package, ... }: { chromium = package.version; };
  linuxDir = "chromium";
  darwinDir = "Chromium";
  bundleId = "org.chromium.Chromium";
  policyDir = "chromium/policies";
}
