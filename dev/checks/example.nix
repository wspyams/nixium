{ lib, pkgs, ... }:
let
  stub =
    id:
    lib.makeOverridable (
      _:
      pkgs.writeShellApplication {
        name = "stub-${id}";
        text = ''echo "$@"'';
      }
    ) { };

  settings = {
    chromium = id: {
      policies.PasswordManagerEnabled = false;
      startup = "last-session";
      preferences = lib.optionalAttrs (id != "vivaldi") { "bookmark_bar.show_on_all_tabs" = true; };
      extensions.oboonakemofpalcgghocfoadofidjkkk = { }; # KeePassXC-Browser
    };
    firefox = _: {
      policies.HttpsOnlyMode = "force_enabled";
      preferences."sidebar.verticalTabs" = true;
      extensions."keepassxc-browser@keepassxc.org" = { };
    };
  };
in
{
  programs.nixium = lib.mapAttrs (
    id: browser:
    {
      enable = true;
      bookmarks = [
        {
          name = "Nix";
          children = [
            {
              name = "Packages";
              url = "https://search.nixos.org";
            }
          ];
        }
      ];
      package = lib.mkDefault (stub id);
    }
    // settings.${browser.engine} id
    //
      lib.optionalAttrs
        (
          !lib.elem id [
            "microsoft-edge"
            "vivaldi"
          ]
        )
        {
          search = {
            default = "nix";
            engines = lib.genAttrs [ "nix" "wiki" ] (name: {
              url = "https://${name}.example.org/?q={searchTerms}";
            });
          };
        }
    // lib.optionalAttrs (id == "vivaldi") { addressBar.position = "bottom"; }
    // lib.optionalAttrs (id == "zen") { layout = "collapsed"; }
  ) (import ../../browsers { inherit lib; });
}
