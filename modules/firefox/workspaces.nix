{
  lib,
  ...
}:
let
  inherit (lib) mkOption types;

  workspace =
    { name, ... }:
    {
      options = {
        id = mkOption {
          type = types.str;
          default = idOf name;
          internal = true;
          description = "The ID that Floorp has for it.";
        };
        name = mkOption {
          type = types.str;
          default = name;
          defaultText = lib.literalMD "the name of the attribute";
          description = "The name, which can change at any time.";
        };
        icon = mkOption {
          type = types.nullOr types.str;
          default = null;
          example = "briefcase";
          description = "The name of an icon of Floorp.";
        };
        container = mkOption {
          type = types.nullOr types.str;
          default = null;
          example = "work";
          description = "The container for its new tabs, one of `containers`.";
        };
      };
    };

  # Its tabs belong to this ID
  idOf =
    name:
    let
      hash = builtins.hashString "sha256" name;
      part = start: length: lib.substring start length hash;
    in
    lib.concatStringsSep "-" [
      (part 0 8)
      (part 8 4)
      (part 12 4)
      (part 16 4)
      (part 20 12)
    ];
in
{
  options = {
    workspaces.spaces = mkOption {
      type = types.attrsOf (types.submodule workspace);
      default = { };
      example = {
        work = {
          name = "Work";
          icon = "briefcase";
        };
      };
      description = ''
        Workspaces. Your own stay as they are. One that you remove here stays in the browser with its
        tabs, until you delete it there.
      '';
    };
  };
}
