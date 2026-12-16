{
  name = "Vivaldi";
  package = { pkgs, ... }: pkgs.vivaldi;
  source = { package, ... }: {
    vivaldi = "${package}/opt/vivaldi/resources/vivaldi/prefs_definitions.json";
  };
  linuxDir = "vivaldi";
  darwinDir = "Vivaldi";
  bundleId = "com.vivaldi.Vivaldi";
  policyDir = "vivaldi/policies";
}
