{
  name = "Microsoft Edge";
  package = { pkgs, ... }: pkgs.microsoft-edge;
  source = { pkgs, ... }: { edge = pkgs.chromium.version; };
  linuxDir = "microsoft-edge";
  darwinDir = "Microsoft Edge";
  bundleId = "com.microsoft.Edgemac";
  policyDir = "opt/edge/policies";
}
