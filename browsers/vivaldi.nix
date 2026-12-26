{
  name = "Vivaldi";
  package = { pkgs, ... }: pkgs.vivaldi;
  source =
    { package, pkgs, ... }:
    {
      # Without building the package, which no cache has
      vivaldi = pkgs.runCommand "vivaldi-preferences.json" { nativeBuildInputs = [ pkgs.dpkg ]; } ''
        dpkg-deb --fsys-tarfile ${package.src} |
          tar --extract --to-stdout ./opt/vivaldi/resources/vivaldi/prefs_definitions.json > "$out"
      '';
    };
  linuxDir = "vivaldi";
  darwinDir = "Vivaldi";
  bundleId = "com.vivaldi.Vivaldi";
  policyDir = "vivaldi/policies";
}
