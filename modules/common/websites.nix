{
  description,
  cookies,
}:
{ lib, ... }:
let
  inherit (lib) mkOption types;
  inherit (import ./values.nix { inherit lib; }) object;

  inherit (import ./website-cookies.nix { inherit lib; }) typeFor;
  notes = { inherit cookies; };

  origin = import ./origin.nix { inherit lib; };
in
{
  options.websites = mkOption {
    type = types.attrsOf (
      types.submodule (
        { config, name, ... }:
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
            cookies = mkOption {
              type = types.attrsOf (typeFor ((origin.parse config.origin).scheme == "https"));
              default = { };
              example.session = {
                value._secret = "/run/agenix/session";
                httpOnly = true;
              };
              description = ''
                ${notes.cookies}
                Cookies by name. One is set when it is not there, also after the website or you deleted
                it, and when its declaration or the content of its file changes. Until then, a new value
                from the website stays. A cookie that the website already has, and did not get from
                here, is never changed: delete it in the browser first.

                Once it is not declared, it goes if it still has the value from here. The profile has the
                value, where programs that you run can read it. What nixium notes about it is a hash.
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
