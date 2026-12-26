{
  callPackage,
  formats,
  lib,
  python3,
  runCommand,
  testers,
}:
let
  typescript = "${callPackage ../typescript { }}/dev/typescript";
  tool = lib.getExe (callPackage ../../modules/chromium/storage/package.nix { name = "cookies"; });

  # What the website does with the cookie, a value or null, and what is then declared for a start
  a.declared = "a";
  b.declared = "b";
  website = website: step: step // { inherit website; };
  cases = {
    set = [
      a
      a
      b
      { }
      { }
    ];
    rotated = [
      a
      (website "new" a)
      a
      b
      (website "b" b)
      (website "new" { })
    ];
    deleted = [
      a
      (website null a)
      (website null { })
    ];
    foreign = [
      (website "mine" a)
      { }
      (website null a)
    ];
    foreignSame = [
      (website "a" a)
      { }
    ];
    attributes = [
      a
      (a // { path = "/other"; })
      (a // { httpOnly = true; })
      { }
    ];
    secret = [
      { secret = "a\n"; }
      { secret = "a"; }
      { secret = null; }
      { secret = "two\nlines"; }
      { secret = "b"; }
      (website "new" { secret = "b"; })
      { secret = "c"; }
      { }
    ];
    unreadable = [
      { secret = null; }
      { secret = "a"; }
    ];
    ended = [
      a
      (a // { expires = 1; })
    ];
  };
in
testers.testEqualContents {
  assertion = "Cookies change only where declared";
  expected = ./cookies.txt;
  actual = runCommand "actual.txt" { nativeBuildInputs = [ python3 ]; } ''
    cases=${(formats.json { }).generate "cases.json" cases}
    HOME=$PWD CASES=$cases EXPECTED=${./cookies.txt} \
      ${typescript}/node_modules/.bin/vitest run --root ${typescript} cookie

    python ${./cookies.py} ${tool} $cases > "$out"
  '';
}
