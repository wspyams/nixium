{
  name = "Brave Origin";
  variantOf = "brave";
  package = { pkgs, ... }: pkgs.brave-origin;
  source = { package, ... }: { brave = package.version; };
  linuxDir = "BraveSoftware/Brave-Origin";
  darwinDir = "BraveSoftware/Brave-Origin";
  bundleId = "com.brave.Browser.origin";
  policyDir = "brave/policies";
}
