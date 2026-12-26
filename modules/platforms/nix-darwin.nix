{
  config,
  lib,
  pkgs,
  ...
}:
let
  nixium = import ../lib.nix { inherit lib; };
  cfg = config.programs.nixium;

  bundleId = id: nixium.browsers.${id}.bundleId;
  domains =
    lib.mapAttrs' (id: lib.nameValuePair (bundleId id)) (
      nixium.machine config (browser: browser.allPolicies)
    )
    // lib.concatMapAttrs (
      id: lib.mapAttrs' (extension: lib.nameValuePair "${bundleId id}.extensions.${extension}")
    ) (nixium.machine config (browser: browser.managedStorage));

  policies = pkgs.linkFarm "nixium-policies" (
    lib.mapAttrs' (
      domain: value:
      lib.nameValuePair "${domain}.plist" (
        pkgs.writeText "${domain}.plist" (lib.generators.toPlist { escape = true; } value)
      )
    ) domains
  );

  applyAs =
    user: browsers:
    lib.concatMapStrings (browser: ''
      sudo --user=${lib.escapeShellArg user} --set-home -- ${lib.getExe browser.apply} || true
    '') (lib.attrValues (nixium.chromium browsers));
in
{
  assertions = nixium.darwinAssertions cfg;
  warnings = nixium.extensionWarnings {
    inherit cfg;
    isDarwin = true;
  };
  environment.systemPackages = nixium.packages cfg;
  system.requiresPrimaryUser = lib.mkIf (nixium.chromium cfg != { }) [ "programs.nixium" ];

  # Home Manager applies its own preferences
  system.activationScripts.postActivation.text = lib.concatStrings (
    [
      "policies=${policies}\n"
      (lib.readFile ../scripts/darwin-policies.sh)
      (lib.optionalString (nixium.chromium cfg != { }) (applyAs config.system.primaryUser cfg))
    ]
    ++ lib.mapAttrsToList (
      name: user: lib.optionalString user.enable (applyAs name (user.programs.nixium or { }))
    ) (config.hjem.users or { })
  );
}
