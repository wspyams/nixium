{
  callPackage,
  formats,
  lib,
  python3,
  runCommand,
  testers,
  writeText,
}:
let
  json = formats.json { };
  typescript = "${callPackage ../typescript { }}/dev/typescript";
  tool = lib.getExe (callPackage ../../modules/chromium/storage/package.nix { name = "indexeddb"; });

  # Made by Chromium 159 with `create` of ../browsers/storage.ts, all in hexadecimal
  database = lib.importJSON ./indexeddb.json;

  counted = declared: { test.counted = declared; };
  named = declared: { test.named = declared; };
  text = "日本 😀 żółć";
  record = {
    inherit text;
    list = [
      1
      (-1.5)
      null
      { }
    ];
  };
  large = lib.concatStrings (lib.genList (i: "a.class-${toString i} { color: red; }\n") 5000);

  put = key: value: { ${key} = value; };
  # A record of the store `named`: 1 as its version, and an object with `mine`
  recordOf =
    key:
    put "00010201${key}" "01ff15fe000000000000000000000000ff106f22046d696e6549027b01"
    // put "00010202${key}" "01";
  number5 = "030000000000001440";
  text5 = "01010035";
  empty = lib.filterAttrs (key: _: lib.match "00010201.*|00010202.*|00010203.*" key == null) database;

  cases = {
    set = [
      { declared = counted { "-1" = record; }; }
      { declared = counted { "-1" = record; }; }
      { declared = counted { "-1".text = "changed"; }; }
      { }
      { }
      {
        declared = counted {
          "-1" = record // {
            id = -1;
          };
        };
      }
      { declared = counted { "-1".id = -2; }; }
    ];
    texts = [
      {
        declared = named {
          ${text} = large;
          "1" = record;
        };
      }
      {
        declared = named {
          ${text} = large;
          "1" = record;
        };
      }
      { declared = named { ${text} = "other"; }; }
      { }
    ];
    ofTheUser = [
      { declared = counted { "1".name = "mine"; }; }
      { declared = named { mine.on = true; }; }
      { }
      { declared = counted { "5".name = "new"; }; }
      { declared = counted { new.name = "new"; }; }
    ];
    numbers = {
      database = empty // recordOf number5;
      steps =
        map (name: { declared = named { ${name}.a = 1; }; }) [
          "6"
          "5"
          "1e3"
          "5.0"
          "-0"
          "NaN"
          "text"
          "9007199254740993"
        ]
        ++ [ { declared = named { "7" = 9007199254740993; }; } ];
    };
    laterText = {
      database = empty // recordOf number5 // recordOf text5;
      notes.named."5" = {
        store = [
          1
          2
        ];
        key = 5;
        value.mine = -1;
      };
      steps = [
        { declared = named { "5".mine = 2; }; }
        { }
        { declared = named { "5".mine = 2; }; }
        { declared = named { "6".mine = 2; }; }
      ];
    };
    otherDatabase = {
      inherit database;
      notes.named.mine = {
        store = [
          1
          2
        ];
        key = "mine";
        value.on = true;
      };
      identity = 1;
      steps = [
        { }
        { declared = named { mine.on = false; }; }
      ];
    };
    recreated = {
      inherit database;
      notes.named.mine = {
        store = [
          9
          2
        ];
        key = "mine";
        value.on = true;
      };
      steps = [
        { }
        { declared = named { mine.on = true; }; }
      ];
    };
    damagedNotes = {
      inherit database;
      notes.named.mine.key = "mine";
      steps = [ { } ];
    };
    emptyStore = {
      database = empty;
      steps = [
        { declared = named { "5".a = 1; }; }
        { declared = named { a = null; }; }
        { declared = named { a = 1; }; }
        { }
      ];
    };
    missing = [
      { declared.test.other.key = 1; }
      { declared.other.counted.key = 1; }
      { }
    ];
    indexed = [ { declared.test.indexed.key = 1; } ];
    incompressible = [
      {
        declared = named {
          key = lib.concatStrings (lib.genList (i: builtins.hashString "sha256" (toString i)) 2000);
        };
      }
    ];
    # The versions of V8 and Blink
    newer = {
      database = database // {
        "0000000002" = "1600000010";
      };
      steps = [ { declared = named { key = 1; }; } ];
    };
    unknownKey = {
      database = database // {
        "0000000009" = "00";
      };
      steps = [ { declared = named { key = 1; }; } ];
    };
    unfinished = {
      database = database // {
        "00000000320101" = "00";
      };
      steps = [ { declared = named { key = 1; }; } ];
    };
    sqlite = {
      inherit database;
      sqlite = true;
      steps = [ { declared = named { key = 1; }; } ];
    };
    absent = {
      steps = [ { declared = named { key = 1; }; } ];
    };
  };
in
testers.testEqualContents {
  assertion = "The IndexedDB of an extension changes only where declared";
  expected = writeText "expected.txt" ''
    absent: there is no IndexedDB yet, so this waits for a later start
    damagedNotes: /build/damagedNotes/id.indexeddb.leveldb/nixium.json is damaged: [json.exception.out_of_range.403] key 'store' not found
    emptyStore: test/named/5: can be a number or a text in this store
    emptyStore: test/named/a: null is not a record
    emptyStore: changed
    emptyStore: changed
    incompressible: test/named/key: is too large
    indexed: indexed: has indexes
    laterText: changed
    laterText: changed
    laterText: test/named/5: exists already, and not from here
    laterText: changed
    missing: test/other/key: there is no such database or store
    missing: other/counted/key: there is no such database or store
    missing: same
    newer: the database has a format that is not known
    numbers: changed
    numbers: test/named/5: exists already, and not from here
    numbers: test/named/1e3: this store has numbers as its keys
    numbers: test/named/5.0: this store has numbers as its keys
    numbers: test/named/-0: this store has numbers as its keys
    numbers: test/named/NaN: this store has numbers as its keys
    numbers: test/named/text: this store has numbers as its keys
    numbers: test/named/9007199254740993: a number is too large
    numbers: test/named/7: a number is too large
    ofTheUser: test/counted/1: exists already, and not from here
    ofTheUser: test/named/mine: exists already, and not from here
    ofTheUser: same
    ofTheUser: test/counted/5: is new in a store that counts its records, so it needs a negative number
    ofTheUser: test/counted/new: this store has numbers as its keys
    otherDatabase: same
    otherDatabase: test/named/mine: exists already, and not from here
    recreated: changed
    recreated: test/named/mine: exists already, and not from here
    set: changed
    set: same
    set: changed
    set: changed
    set: same
    set: changed
    set: test/counted/-1: does not fit its key
    sqlite: the browser keeps this in SQLite, which is not supported yet
    texts: changed
    texts: same
    texts: changed
    texts: changed
    unfinished: the browser has not ended a change, so this waits for a later start
    unknownKey: a key has an unknown type
  '';
  actual =
    runCommand "actual.txt"
      {
        nativeBuildInputs = [ (python3.withPackages (python: [ python.plyvel ])) ];
      }
      ''
        HOME=$PWD ${typescript}/node_modules/.bin/vitest run --root ${typescript} record

        python ${./indexeddb.py} ${tool} ${
          json.generate "cases.json" (
            lib.mapAttrs (
              _: case:
              if lib.isList case then
                {
                  inherit database;
                  steps = case;
                }
              else
                case
            ) cases
          )
        } > "$out"
      '';
}
