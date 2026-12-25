{
  actionlint,
  nixfmt,
  rustfmt,
  shellcheck,
  shfmt,
  treefmt,
}:
treefmt.withConfig {
  runtimeInputs = [
    actionlint
    nixfmt
    rustfmt
    shellcheck
    shfmt
  ];
  settings = {
    on-unmatched = "info";
    tree-root-file = "flake.nix";
    excludes = [ "data/*" ];
    formatter = {
      nixfmt = {
        command = "nixfmt";
        includes = [ "*.nix" ];
      };
      rustfmt = {
        command = "rustfmt";
        options = [ "--edition=2024" ];
        includes = [ "*.rs" ];
      };
      shfmt = {
        command = "shfmt";
        options = [
          "--indent=2"
          "--write"
        ];
        includes = [ "*.sh" ];
      };
      shellcheck = {
        command = "shellcheck";
        options = [
          "--shell=bash"
          "--exclude=SC2154"
        ];
        includes = [ "*.sh" ];
      };
      actionlint = {
        command = "actionlint";
        includes = [ ".github/workflows/*.yml" ];
      };
    };
  };
}
