{
  description,
  cookies,
  indexedDB,
}:
{ lib, ... }:
let
  inherit (lib) mkOption types;
  inherit (import ./values.nix { inherit lib; }) object value;

  inherit (import ./website-cookies.nix { inherit lib; }) typeFor;
  notes = { inherit cookies indexedDB; };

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
            indexedDB = mkOption {
              type = types.attrsOf (types.attrsOf (types.attrsOf value));
              default = { };
              example.settings.options.theme.dark = true;
              description = ''
                ${notes.indexedDB}
                Records by database, store and key, only where the website has made the database and the
                store before. In a store with numbers as its keys, write one as `"5"`.

                An object is merged into the record from here at every start. A record that the website
                already has, and did not get from here, is never changed. Once it is not declared, a
                record goes as a whole, unless it was changed since.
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
