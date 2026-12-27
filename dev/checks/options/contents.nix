{ checks, lib }:
let
  extensionsOf =
    modules: browser: extensions:
    lib.mapAttrs (_: entry: lib.filterAttrs (_: values: values != null) entry.storage)
      (checks.evaluateWith { inherit modules; } { ${browser} = { inherit extensions; }; })
      .config.programs.nixium.${browser}.extensions;
  unsafe = [ ../../../modules/chromium/unsafe.nix ];

  violentmonkey = "jinjaccalgkegednnccohejagnlnfdag";
  stylus = "clngdbkpkpeebahjckkjfobafhncgmne";

  scriptsWith =
    settings:
    (extensionsOf [ ] "helium" {
      violentmonkey = settings // {
        enable = true;
      };
    }).${violentmonkey}.local;
  stylesWith =
    styles:
    (extensionsOf unsafe "helium" {
      stylus = {
        enable = true;
        inherit styles;
      };
    }).${stylus}.indexedDB.stylish.styles;

  url = "https://example.org/library.js";
  library = builtins.toFile "library.js" "library";
  script =
    lines:
    builtins.toFile "example.user.js" (
      lib.concatLines (
        [ "// ==UserScript==" ] ++ map (line: "// @${line}") lines ++ [ "// ==/UserScript==" ]
      )
    );
  example = script [
    "name        Example"
    "name:DE     Beispiel"
    "match       https://example.org/*"
    "match       https://example.com/*"
    "exclude-match https://example.org/no"
    "run-at      document-idle"
    "require     ${url}"
    "noframes"
  ];
  withLibrary = {
    libraries.${url} = library;
    scripts.example = {
      id = 7;
      source = example;
    };
  };

  style =
    lines:
    builtins.toFile "example.user.less" (
      lib.concatLines ([ "/* ==UserStyle==" ] ++ map (line: "@${line}") lines ++ [ "==/UserStyle== */" ])
    );
  updates = "updateURL https://example.org/example.user.less";
  exampleStyle = style [
    "name Example"
    updates
    ''var select flavor "Flavor" ["latte:Latte*", "mocha:Mocha"]''
    ''var checkbox logo "Logo" 1''
    ''var range blur "Blur" [20, 0, 100, 1, 'px']''
    ''var text font "Font" "Inter"''
    ''var color accent "Accent" #ff0000''
  ];

  fails = value: !(builtins.tryEval (builtins.toJSON value)).success;
in
checks.compare {
  "a script" = {
    expr = scriptsWith withLibrary;
    expected = {
      "code:7" = lib.readFile example;
      "req:${url}" = "library";
      "scr:7" = {
        config = {
          enabled = 1;
          removed = 0;
          shouldUpdate = 0;
        };
        meta = {
          name = "Example";
          "name:de" = "Beispiel";
          match = [
            "https://example.org/*"
            "https://example.com/*"
          ];
          excludeMatch = [ "https://example.org/no" ];
          runAt = "document-idle";
          require = [ url ];
          noframes = true;
          exclude = [ ];
          grant = [ ];
          include = [ ];
          resources = { };
        };
        props = {
          id = 7;
          position = 7;
        };
      };
    };
  };
  "settings next to scripts" = {
    expr = (scriptsWith (withLibrary // { settings.showBadge = "total"; })).options;
    expected.showBadge = "total";
  };
  "scripts in Firefox" = {
    expr =
      (extensionsOf [ ] "firefox" {
        violentmonkey = withLibrary // {
          enable = true;
        };
      })."{aecec67f-0d10-4fa7-b7c7-609a2db280cf}".local;
    expected = scriptsWith withLibrary;
  };
  "nothing without scripts" = {
    expr = extensionsOf [ ] "helium" { violentmonkey.enable = true; };
    expected.${violentmonkey} = { };
  };

  "variables of a style" = {
    expr =
      lib.mapAttrs (_: var: { inherit (var) default value; })
        (stylesWith {
          example = {
            id = 7;
            source = exampleStyle;
            variables = {
              flavor = "mocha";
              logo = false;
            };
          };
        })."-7".usercssData.vars;
    expected = {
      flavor = {
        default = "latte";
        value = "mocha";
      };
      logo = {
        default = "1";
        value = "0";
      };
      blur = {
        default = 20;
        value = null;
      };
      font = {
        default = "Inter";
        value = null;
      };
      accent = {
        default = "#ff0000";
        value = null;
      };
    };
  };
  "a style of sections" = {
    expr = stylesWith {
      "No underlines" = {
        id = 7;
        enable = false;
        sections = [
          {
            code = "a { }";
            domains = [ "example.org" ];
          }
        ];
      };
    };
    expected."-7" = {
      name = "No underlines";
      enabled = false;
      sections = [
        {
          code = "a { }";
          domains = [ "example.org" ];
        }
      ];
    };
  };

  "refusals" = {
    expr = lib.mapAttrs (_: fails) {
      missingLibrary = scriptsWith (withLibrary // { libraries = { }; });
      resource = scriptsWith { scripts.example.source = script [ "resource icon ${url}" ]; };
      noHeader = scriptsWith { scripts.example.source = library; };
      sameId = scriptsWith (
        lib.recursiveUpdate withLibrary {
          scripts.other = {
            id = 7;
            source = script [ "name Other" ];
          };
        }
      );
      unknownVariable = stylesWith {
        example = {
          source = exampleStyle;
          variables.flavour = "mocha";
        };
      };
      wrongChoice = stylesWith {
        example = {
          source = exampleStyle;
          variables.flavor = "vanilla";
        };
      };
      noUpdates = stylesWith { example.source = style [ "name Example" ]; };
      emptyStyle = stylesWith { example = { }; };
      stylesWithoutUnsafe = extensionsOf [ ] "helium" {
        stylus = {
          enable = true;
          styles.example.source = exampleStyle;
        };
      };
    };
    expected = lib.genAttrs [
      "missingLibrary"
      "resource"
      "noHeader"
      "sameId"
      "unknownVariable"
      "wrongChoice"
      "noUpdates"
      "emptyStyle"
      "stylesWithoutUnsafe"
    ] (_: true);
  };
}
