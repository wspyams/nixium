{
  formats,
  jq,
  lib,
  pkgs,
  python3,
  runCommand,
  sources,
  testers,
  util-linux,
  writeShellScriptBin,
}:
let
  json = formats.json { };

  launch =
    settings:
    lib.getExe
      (lib.evalModules {
        specialArgs = { inherit pkgs; };
        modules = [
          (import ../../modules/common sources)
          { programs.nixium.helium = settings; }
          {
            # Another instance could start now
            programs.nixium.helium.package = writeShellScriptBin "helium" ''
              ${lib.getExe' util-linux "flock"} --nonblock net.imput.helium/nixium-apply.lock \
                echo started >> starts
            '';
          }
        ];
      }).config.programs.nixium.helium.finalPackage;

  before = {
    bookmark_bar.visibility_state = 0;
    default_search_provider_data.template_url_data.keyword = "chosen";
    helium.browser.layout = 0;
    helium.containers.used = {
      own = container "own" "Work";
      t-1 = container "t-1" "Temporary";
    };
    other = "kept";
  };
  container = id: name: {
    inherit id name;
    icon = 5;
    background_color = -1;
  };
  work = name: {
    work = {
      inherit name;
      icon = "briefcase";
      color = "orange";
    };
    new = {
      icon = "cart";
      color = "orange";
    };
  };
  containersWith = name: rec {
    list = [
      {
        id = "own";
        inherit name;
        icon = 1;
        background_color = -356290;
      }
      {
        id = "${builtins.hashString "sha256" "new"}-time";
        name = "new";
        icon = 2;
        background_color = -356290;
      }
    ];
    nixium = {
      work = "own";
      new = (lib.last list).id;
    };
    inherit (before.helium.containers) used;
  };

  extension = "eimadpbcbfnmbkopoojfekhnkhdbieeh";
  brightness = value: { ${extension}.storage.sync.theme.brightness = value; };
  contrast = {
    ${extension}.storage.sync = {
      theme.contrast = 90;
      # More than fits into an argument
      large = lib.genAttrs (map toString (lib.range 1 20000)) (_: true);
    };
  };
  relaunch =
    extensions:
    launch {
      inherit extensions;
      containers = work "Job";
      layout = "vertical";
      bookmarksBar.show = false;
      profileSettings.Default.layout = "compact";
    };
in
testers.testEqualContents {
  assertion = "The launcher changes only declared preferences and storage";
  expected = json.generate "expected.json" [
    {
      bookmark_bar = {
        show_on_all_tabs = false;
        visibility_state = 1;
      };
      helium = {
        browser.layout = 1;
        containers = containersWith "Job" // {
          enabled = true;
        };
      };
      other = "kept";
    }
    {
      bookmark_bar = { };
      helium = {
        browser = { };
        containers = containersWith "Work";
      };
      other = "kept";
    }
    {
      brightness = 80;
      contrast = 90;
    }
    {
      brightness = 70;
      contrast = 90;
    }
    { contrast = 90; }
    { }
    { }
    { }
  ];
  actual =
    runCommand "actual.json"
      {
        nativeBuildInputs = [
          jq
          (python3.withPackages (python: [ python.plyvel ]))
          util-linux
        ];
        env.XDG_CONFIG_HOME = ".";
      }
      ''
        storage() {
          for database in net.imput.helium/*/Sync*/${extension}; do
            python -c 'import plyvel, sys; print(plyvel.DB(sys.argv[1]).get(b"theme").decode())' \
              "$database" >> storage.json
          done
        }
        install -D --mode=600 ${json.generate "before.json" before} net.imput.helium/Default/Preferences
        install -D --mode=600 ${json.generate "before.json" before} "net.imput.helium/Profile 1/Preferences"
        ${launch {
          layout = "vertical";
          bookmarksBar.show = true;
          preferences.homepage = "https://example.org/";
          extensions = lib.recursiveUpdate (brightness 80) contrast;
          containers = work "Work";
          resetsSearch = true;
          search = {
            engines.nix.url = "https://example.org/?q={searchTerms}";
            default = "nix";
          };
          profileSettings."Profile 1" = {
            layout = "dynamic";
            extensions = brightness 70;
          };
        }}
        storage
        mkdir net.imput.helium/nixium-backup/Default/id.{new,original}
        ${relaunch contrast}
        [ "$(ls net.imput.helium/nixium-backup/Default)" = "Sync Extension Settings" ]
        storage
        echo '[1' > net.imput.helium/nixium-storage.json
        ${relaunch contrast}
        ${relaunch { ${extension}.storage.sync = { }; }}
        storage

        # A browser that restarted itself has no launcher, only this socket
        ln -s "$PWD/socket" net.imput.helium/SingletonSocket
        python -c 'import socket, subprocess, sys
        server = socket.socket(socket.AF_UNIX)
        server.bind(sys.argv[1])
        subprocess.run(sys.argv[2], check=True)' "$PWD/socket" ${launch { layout = "vertical"; }}

        jq --slurp --sort-keys 'walk(strings |= sub("-[0-9]{9,}$"; "-time"))' net.imput.helium/*/Preferences storage.json > "$out"

        [ "$(wc -l < starts)" = 5 ]
        flock net.imput.helium/nixium-apply.lock sh -c "touch applying; sleep 3; rm applying" &
        until [ -e applying ]; do sleep 0.1; done
        ${launch { layout = "vertical"; }}
        [ ! -e applying ]
        wait
      '';
}
