{ description }:
{ lib, ... }:
let
  inherit (lib) mkOption types;
  inherit (import ./values.nix { inherit lib; }) object;

  origin = import ./origin.nix { inherit lib; };
in
{
  options.websites = mkOption {
    type = types.attrsOf (
      types.submodule (
        { name, ... }:
        {
          options = {
            origin = mkOption {
              type = origin.type;
              default = name;
              internal = true;
              readOnly = true;
              description = "The name of the entry.";
            };
            localStorage = mkOption {
              type = object;
              default = { };
              description = ''
                Values by key. A text is stored as it is, anything else as JSON. An object is merged
                into the one that the website has there.
              '';
            };
          };
        }
      )
    );
    default = { };
    example."https://www.twitch.tv".localStorage = {
      bttv_settings.splitChat = true;
    };
    description = ''
      ${description}
      By origin, such as `https://www.twitch.tv`: without a path, and every subdomain is another one.
    '';
  };
}
