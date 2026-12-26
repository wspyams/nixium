{ id, lib }:
lib.modules.importApply ../common/containers.nix {
  colors = [
    "blue"
    "cyan"
    "gray"
    "green"
    "orange"
    "pink"
    "purple"
    "red"
    "violet"
    "yellow"
  ];
  icons = [
    "briefcase"
    "cart"
    "chill"
    "circle"
    "dollar"
    "fence"
    "fingerprint"
    "food"
    "fruit"
    "gift"
    "pet"
    "tree"
    "vacation"
  ]
  ++ lib.optional (id != "firefox-esr") "robot";
  preferences = [
    "privacy.userContext.enabled"
    "privacy.userContext.ui.enabled"
  ];
  note = ''

    Do not use `policies.Containers.Default`, which gives existing containers wrong names.

    With this, configuration files of the browser such as `librewolf.overrides.cfg` run with full
    access to it.
  '';
}
