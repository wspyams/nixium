{
  name = "ungoogled-chromium";
  package = { pkgs, ... }: pkgs.ungoogled-chromium;
  source = { pkgs, ... }: {
    ungoogled =
      (builtins.fromJSON (
        builtins.readFile "${pkgs.path}/pkgs/applications/networking/browsers/chromium/info.json"
      )).ungoogled-chromium.deps.ungoogled-patches.rev;
  };
  linuxDir = "chromium";
  darwinDir = "Chromium";
  bundleId = "org.chromium.Chromium";
  policyDir = "chromium/policies";
  # Its patches remove the update checks that do this
  installsFromPolicies = false;
}
