{
  checks,
  lib,
}:
let
  isAccepted =
    arguments: browser: settings:
    let
      result =
        (checks.evaluateWith arguments { ${browser} = settings; }).config.programs.nixium.${browser};
    in
    (builtins.tryEval (lib.deepSeq result.allPolicies result.finalPackage.drvPath)).success;
  expect = expected: arguments: browser: settings: {
    expr = isAccepted arguments browser settings;
    inherit expected;
  };
  accepts = expect true { };
  refuses = expect false { };

  inStore = "${./refusals.nix}";
  # With an ID that exists, so that nothing else is wrong
  storageOfBrave = local: {
    extensions.oboonakemofpalcgghocfoadofidjkkk.storage = { inherit local; };
  };
  storageOfFirefox = local: {
    extensions."keepassxc-browser@keepassxc.org".storage = { inherit local; };
  };
  website = settings: { websites."https://example.org" = settings; };
  cookie = settings: website { cookies.token = settings; };
  container = {
    icon = "cart";
    color = "red";
  };

  withoutStore.source = builtins.path {
    name = "without-mods";
    path = ../../..;
    filter = path: _: baseNameOf path != "mods.json";
  };
  withoutUnfree.packages = checks.withoutUnfree;
in
checks.compare {
  "a secret of an extension in Brave" = accepts "brave" (storageOfBrave {
    token._secret = "/run/token";
  });
  "a secret of an extension in Firefox" = accepts "firefox" (storageOfFirefox {
    token._secret = "/run/token";
  });
  "a secret that Nix would copy to its store" = refuses "brave" (storageOfBrave {
    token._secret = ./refusals.nix;
  });
  "a secret in the store" = refuses "firefox" (storageOfFirefox {
    token._secret = inStore;
  });
  "a secret in the store by another path" = refuses "brave" (storageOfBrave {
    token._secret = "/run/..${inStore}";
  });
  "a secret in a list" = refuses "brave" (storageOfBrave {
    list = [ { _secret = "/run/token"; } ];
  });
  "a secret in the localStorage of a website" = refuses "firefox" (website {
    localStorage.a.b._secret = "/run/token";
  });

  "a cookie" = accepts "firefox" (cookie {
    value = "a b";
  });
  "a cookie that would end early" = refuses "firefox" (cookie {
    value = "a;b";
  });
  "a cookie with a secret in the store" = refuses "firefox" (cookie {
    value._secret = inStore;
  });
  "a cookie of another domain" = refuses "firefox" (cookie {
    value = "a";
    domain = "ample.org";
  });
  "a cookie for all websites without HTTPS" = refuses "firefox" (cookie {
    value = "a";
    secure = false;
    sameSite = "none";
  });
  "a cookie with a wrong name" = refuses "firefox" (website {
    cookies."a=b".value = "c";
  });

  "a search engine that does not exist" = refuses "brave" { search.default = "missing"; };
  "a search engine without a place for the words" = refuses "firefox" {
    search.engines.nix.url = "https://example.org";
  };
  "a bookmark without an address" = refuses "firefox" { bookmarks = [ { name = "Nix"; } ]; };
  "a style sheet that is no text" = refuses "firefox" { css.interface = true; };

  "a container with an unknown icon" = refuses "firefox-esr" {
    containers.work = container // {
      icon = "robot";
    };
  };
  "containers next to their preference" = refuses "helium" {
    containers.work = container;
    preferences."helium.containers.list" = [ ];
  };

  "workspaces in Firefox" = refuses "firefox" { workspaces.work = { }; };
  "a workspace in a container of all profiles" = accepts "zen" {
    containers = { inherit container; };
    profileSettings.work.workspaces.work.container = "container";
  };
  "a workspace in a container that does not exist" = refuses "zen" {
    workspaces.work.container = "missing";
  };
  "a workspace without the store of Zen" = expect true withoutStore "zen" { workspaces.work = { }; };

  "a mod" = accepts "zen" {
    mods.remove-tab-x = {
      enable = true;
      preferences."mod.remove-tab-x.scope" = "pinned";
    };
    profileSettings.work.mods.remove-tab-x.enable = false;
  };
  "a mod that does not exist" = refuses "zen" { mods.remove-tab-y.enable = true; };
  "a mod with an unknown preference" = refuses "zen" {
    mods.remove-tab-x.preferences.missing = true;
  };
  "a mod with a wrong choice" = refuses "zen" {
    mods.remove-tab-x.preferences."mod.remove-tab-x.scope" = "missing";
  };
  "a mod without unfree packages" = expect false withoutUnfree "zen" {
    mods.remove-tab-x.enable = true;
  };
  "a mod of your own without unfree packages" = expect true withoutUnfree "zen" {
    mods.own.src = ./.;
  };

  "a key that is not ASCII" = accepts "zen" { keyboardShortcuts.key_find.key = "ü"; };
  "an unknown keyboard shortcut" = refuses "zen" { keyboardShortcuts.missing.key = "a"; };
  "an unknown key" = refuses "zen" { keyboardShortcuts.key_find.key = "F2"; };
}
