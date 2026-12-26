{
  callPackage,
  formats,
  lib,
  python3,
  runCommand,
  testers,
  util-linux,
  writeText,
}:
let
  json = formats.json { };
  typescript = "${callPackage ../typescript { }}/dev/typescript";
  tool = lib.getExe (callPackage ../../modules/chromium/storage/package.nix { });

  unreadable = lib.mapAttrs (_: _secret: { inherit _secret; }) {
    binary = runCommand "binary" { } "printf '\\xff' > $out";
    directory = "/";
    empty = writeText "empty" "\n";
    missing = "/missing";
    pipe = "/build/pipe";
  };

  cases = {
    merge = {
      before = {
        options = ''{"autoUpdate":1,"sync":{"services":{},"on":true}}'';
        list = "[1,2]";
        untouched = ''{ "b": 1.50, "a": "\u017c" }'';
      };
      declared = {
        options.autoUpdate = 7;
        options.sync.on = false;
        list = [ 3 ];
        new.value = true;
      };
      after = {
        options = ''{"autoUpdate":7,"sync":{"on":false,"services":{}}}'';
        list = "[3]";
        new = ''{"value":true}'';
        untouched = ''{ "b": 1.50, "a": "\u017c" }'';
      };
    };
    remove = {
      before = {
        options = ''{"autoUpdate":7,"sync":{"services":{}}}'';
        encoded = ''"N4Ig"'';
        single = "true";
      };
      previous = {
        options.autoUpdate = 7;
        encoded.value = 1;
        single = true;
        missing = 1;
      };
      after = {
        options = ''{"sync":{"services":{}}}'';
        encoded = ''"N4Ig"'';
      };
    };
    changedSince = rec {
      before = {
        emptyToList = "[1]";
        emptyToObject = ''{"mine":1}'';
        numberToList = "[1]";
        number = "8";
      };
      previous = {
        emptyToList = { };
        emptyToObject = { };
        numberToList = 7;
        number = 7;
      };
      after = before;
    };
    otherKind = {
      before = {
        toObject = "7";
        toNumber = ''{"a":1}'';
        toList = ''"text"'';
      };
      previous = {
        toObject = 7;
        toNumber.a = 1;
        toList = "text";
      };
      declared = {
        toObject = { };
        toNumber = 7;
        toList = [ 1 ];
      };
      after = {
        toObject = "{}";
        toNumber = "7";
        toList = "[1]";
      };
    };
    names = {
      before."a.b" = ''{"c.d":1,"zażółć":"😀"}'';
      declared."a.b"."zażółć" = "日本";
      previous."a.b"."c.d" = 1;
      after."a.b" = ''{"zażółć":"日本"}'';
    };
    large = rec {
      before.scripts = builtins.toJSON (lib.genList (i: "script ${toString i}") 5000);
      declared.option = 1;
      after = before // {
        option = "1";
      };
    };
    equal = rec {
      before.number = "1.0";
      declared.number = 1;
      after = before;
    };
    create = {
      declared.option = 1;
      after.option = "1";
    };
    cleared = {
      isCleared = true;
      declared.option = 1;
      after.option = "1";
    };
    nothingToRemove = {
      previous.option = 1;
      after = null;
    };
    objectOverString = rec {
      before.options = ''"N4Ig"'';
      declared.options.autoUpdate = 7;
      after = before;
      fails = true;
    };
    stringOverObject = rec {
      before.options = ''{"mine":1}'';
      declared.options = "N4Ig";
      after = before;
      fails = true;
    };
    numberOverList = rec {
      before.option = "[1]";
      declared.option = 7;
      after = before;
      fails = true;
    };
    secrets = {
      before = {
        options = ''{"mine":1,"token":"old-secret"}'';
        removed = ''"old-secret"'';
      }
      // lib.mapAttrs (_: _: ''"stored"'') unreadable;
      previous = {
        options.token._secret = "/before";
        removed._secret = "/removed";
      }
      // unreadable;
      declared = {
        options.token._secret = writeText "secret" "new-secret\n";
      }
      // unreadable;
      after = {
        options = ''{"mine":1,"token":"new-secret"}'';
      }
      // lib.mapAttrs (_: _: ''"stored"'') unreadable;
    };
    locked = rec {
      before.option = "1";
      declared.option = 2;
      after = before;
      fails = true;
    };
    corrupt = rec {
      before.option = "1";
      declared.option = 2;
      after = before;
      fails = true;
    };
  };

  # Chromium keeps apart what was set as a secret, so `storage.py` has its own steps for them
  databases = removeAttrs cases [ "secrets" ];
  merges = removeAttrs cases [
    "corrupt"
    "locked"
  ];
in
testers.testEqualContents {
  assertion = "The storage of an extension changes only where declared";
  expected = json.generate "expected.json" (
    lib.mapAttrs (_: case: {
      data = case.after;
      failed = case.fails or false;
      sameFiles = case ? before && case.after == case.before;
      backup = (if case ? before && case.after != case.before then case.before else null);
    }) databases
  );
  actual =
    runCommand "actual.json"
      {
        nativeBuildInputs = [
          (python3.withPackages (python: [ python.plyvel ]))
          util-linux
        ];
      }
      ''
        mkfifo /build/pipe

        HOME=$PWD CASES=${json.generate "merges.json" merges} \
          ${typescript}/node_modules/.bin/vitest run --root ${typescript} merge feature

        python ${./storage.py} ${tool} ${json.generate "unreadable.json" unreadable} ${json.generate "cases.json" databases} > "$out"
      '';
}
