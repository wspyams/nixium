{ lib, pkgs, ... }:
let
  stub =
    id:
    pkgs.writeShellApplication {
      name = "stub-${id}";
      text = ''echo "$@"'';
    };
in
{
  programs.nixium = lib.mapAttrs (
    id: _:
    {
      enable = true;
      package = lib.mkDefault (stub id);
      policies.PasswordManagerEnabled = false;
      startup = "last-session";
      preferences = lib.optionalAttrs (id != "vivaldi") { "bookmark_bar.show_on_all_tabs" = true; };
      extensions.oboonakemofpalcgghocfoadofidjkkk = { }; # KeePassXC-Browser
    }
    // lib.optionalAttrs (id == "vivaldi") { addressBar.position = "bottom"; }
  ) (import ../../browsers { inherit lib; });
}
