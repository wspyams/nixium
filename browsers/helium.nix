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
}
