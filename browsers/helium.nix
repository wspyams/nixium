{
  name = "Helium";
  package = { pkgs, sources }: pkgs.callPackage "${sources.helium}/helium.nix" { };
  linuxOnly = true;
  source = { package, ... }: { helium = package.version; };
  linuxDir = "net.imput.helium";
  darwinDir = "net.imput.helium";
  bundleId = "net.imput.helium";
  policyDir = "chromium/policies";
  flagsArgument = "flags";
  # Helium does not send its version, and without one the store offers nothing.
  # Any high version gets the latest package
  updateUrl = "https://clients2.google.com/service/update2/crx?prodversion=999";
}
