{
  name = "Firefox Nightly";
  engine = "firefox";
  package =
    arguments:
    import ../packages/firefox.nix arguments {
      branch = "nightly";
      name = "Firefox Nightly";
    };
  linuxOnly = true;
  source = { package, ... }: { firefox = "${package}/lib/${package.unwrapped.libName}"; };
  policyDir = "firefox/policies";
}
