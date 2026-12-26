{
  callPackage,
  formats,
  lib,
  python3,
  runCommand,
  testers,
}:
let
  json = formats.json { };
  typescript = "${callPackage ../typescript { }}/dev/typescript";
  tool = lib.getExe (
    callPackage ../../modules/chromium/storage/package.nix { name = "localstorage"; }
  );

  # What the website has stored. Each step is a run on the result of the one before, with what is
  # declared for it or with what the website changes first
  cases = {
    set = {
      before.mine = "text";
      steps = [
        {
          declared = {
            theme = "dark";
            number = 7;
            nothing = null;
            list = [ 1.5 ];
            "日本" = "żółć 😀";
            latin = "é";
            settings.a.b = true;
          };
        }
        {
          declared = {
            theme = "dark";
            number = 7;
            nothing = null;
            list = [ 1.5 ];
            "日本" = "żółć 😀";
            latin = "é";
            settings.a.b = true;
          };
        }
        { declared.theme = "light"; }
        { }
        { }
      ];
    };
    merge = {
      before.settings = ''{"z":{"x":1,"mine":[1]},"a":"\u00e9","same":2,"on":false}'';
      steps = [
        {
          declared.settings = {
            z.x = 2;
            z.new = { };
            same = 2;
            on = true;
          };
        }
        { declared.settings.z.x = 3; }
        { }
      ];
    };
    changedSince = {
      steps = [
        {
          declared = {
            theme = "dark";
            other = "dark";
            settings.a = 1;
            settings.b = 1;
          };
        }
        {
          website = {
            theme = "light";
            other = "light";
            settings = ''{"a":2,"b":1,"mine":0}'';
          };
          declared.other = "dark";
        }
        {
          website.other = null;
          declared.other = "dark";
        }
      ];
    };
    adopted.steps = [
      {
        declared = {
          theme = "dark";
          other = 1;
        };
      }
      {
        website.theme = "light";
        declared = {
          theme = "light";
          other = 2;
        };
      }
      {
        website.theme = "blue";
        declared.theme = "light";
      }
      {
        website.theme = "red";
        declared = {
          theme = "red";
          other = 3;
        };
      }
      { declared.theme = "green"; }
      {
        website.theme = "gray";
        declared = {
          theme = "gray";
          other = 4;
        };
      }
      { }
    ];
    ofTheWebsite = {
      before.theme = "dark";
      steps = [
        { declared.theme = "dark"; }
        { declared.theme.a = 1; }
        { }
      ];
    };
    otherKinds = {
      before.settings = ''{"list":[1],"text":"secret","object":{"a":1}}'';
      steps = [
        { declared.settings = "text"; }
        { declared.settings.list.a = 1; }
        { declared.settings.text = [ ]; }
        { declared.settings.object = 1; }
        { declared.settings.object.b = 1; }
        { declared.settings = 1; }
      ];
    };
    laterKinds = {
      steps = [
        { declared.settings = "text"; }
        { declared.settings.a = 1; }
        { declared.settings = "text"; }
        { declared.settings = { }; }
      ];
    };
    noObject = {
      before = {
        list = "[1]";
        text = "secret";
        half = ''{"secret'';
        deep = lib.strings.replicate 100000 "[";
        deepObject = lib.strings.replicate 100000 ''{"a":'';
      };
      steps = map (name: { declared.${name}.a = 1; }) [
        "list"
        "text"
        "half"
        "deep"
        "deepObject"
      ];
    };
    # Half of a character. Firefox can write it again, but not the JSON library
    notUnicode = {
      before.settings = ''{"mine":"\ud800secret"}'';
      steps = [ { declared.settings.a = 1; } ];
    };
    large = {
      steps = [ { declared.text = lib.strings.replicate 11000000 "x"; } ];
    };
    create = {
      fresh = true;
      steps = [
        { }
        { declared.settings.a = 1; }
        { declared.settings.a = 2; }
      ];
    };
    missing = {
      fresh = true;
      files."Local Storage/leveldb__tmp_for_rebuild/CURRENT" = "MANIFEST-000001\n";
      steps = [ { declared.theme = "dark"; } ];
    };
    sqlite = {
      files.LocalStorage = "";
      steps = [ { declared.theme = "dark"; } ];
    };
    damagedManifest = {
      files."Local Storage/leveldb/CURRENT" = "MANIFEST-999999\n";
      steps = [ { declared.theme = "dark"; } ];
    };
    # Files with the names that LevelDB would give to its next tables
    unfinishedTables = {
      before.mine = "text";
      files = lib.genAttrs (map (number: "Local Storage/leveldb/${lib.fixedWidthNumber 6 number}.ldb") (
        lib.range 6 30
      )) (_: "unfinished");
      steps = [ { declared.theme = "dark"; } ];
    };
    newer = {
      records."VERSION" = "2";
      steps = [ { declared.theme = "dark"; } ];
    };
    damagedNotes = {
      records."NIXIUM" = ''{"secret":1}'';
      steps = [ { declared.theme = "dark"; } ];
    };
    damagedMetadata = {
      before.mine = "text";
      records."META:https://example.org" = "\\u0008";
      steps = [
        { declared.theme = "dark"; }
        { }
      ];
    };
    missingMetadata = {
      records."_https://example.org\\u0000\\u0001mine" = "\\u0001text";
      steps = [ { declared.theme = "dark"; } ];
    };
    unknownFormat = {
      before.mine = "text";
      records."_https://example.org\\u0000\\u0001theme" = "\\u0002secret";
      steps = [
        { declared.theme = "dark"; }
        { }
      ];
    };
    locked = {
      locked = true;
      steps = [ { declared.theme = "dark"; } ];
    };
  };
  merges = lib.getAttrs [
    "adopted"
    "changedSince"
    "laterKinds"
    "merge"
    "noObject"
    "ofTheWebsite"
    "otherKinds"
    "set"
  ] cases;
in
testers.testEqualContents {
  assertion = "The localStorage of websites changes only where declared";
  expected = ./localstorage.txt;
  actual =
    runCommand "actual.txt"
      {
        nativeBuildInputs = [
          (python3.withPackages (python: [ python.plyvel ]))
        ];
      }
      ''
        HOME=$PWD CASES=${json.generate "merges.json" merges} EXPECTED=${./localstorage.txt} \
          ${typescript}/node_modules/.bin/vitest run --root ${typescript} localstorage

        python ${./localstorage.py} ${tool} ${json.generate "cases.json" cases} > "$out"
      '';
}
