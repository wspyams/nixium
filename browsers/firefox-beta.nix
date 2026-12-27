{
  name = "Firefox Beta";
  variantOf = "firefox";
  engine = "firefox";
  package =
    arguments:
    import ../packages/firefox.nix arguments {
      branch = "beta";
      name = "Firefox Beta";
    };
  linuxOnly = true;
  source = { package, ... }: { firefox = "${package}/lib/${package.unwrapped.libName}"; };
  policyDir = "firefox/policies";
}
