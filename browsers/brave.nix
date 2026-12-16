{
  name = "Brave";
  package = { pkgs, ... }: pkgs.brave;
  source = { package, ... }: { brave = package.version; };
  linuxDir = "BraveSoftware/Brave-Browser";
  darwinDir = "BraveSoftware/Brave-Browser";
  bundleId = "com.brave.Browser";
  policyDir = "brave/policies";
}
