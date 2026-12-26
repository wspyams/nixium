{
  colors,
  icons,
  preferences,
  note ? "",
}:
{ config, lib, ... }:
let
  inherit (lib) mkOption types;

  container =
    { name, ... }:
    {
      options = {
        name = mkOption {
          type = types.str;
          default = name;
          defaultText = lib.literalMD "the name of the attribute";
          description = "The name to show. Another name does not change the data.";
        };
        icon = mkOption {
          type = types.enum icons;
          description = "The icon.";
        };
        color = mkOption {
          type = types.enum colors;
          description = "The color.";
        };
      };
    };
in
{
  options = {
    containers = mkOption {
      type = types.attrsOf (types.submodule container);
      default = { };
      example.work = {
        name = "Work";
        icon = "briefcase";
        color = "orange";
      };
      description = ''
        Containers, which keep the cookies and other data of websites apart. What you change about
        them in the browser lasts until it starts again. The attribute belongs to the data: with
        another one you get a new container.

        Your own containers stay, and one with the same name is used, with its data. One that you remove here also stays in the browser with its data,
        until you delete it there.
      ''
      + note;
    };

    # Inside the type, where `preferences = lib.mkDefault { … }` does not lose to it
    preferences = mkOption {
      type = types.submodule {
        config = lib.mkIf (config.containers != { }) (
          lib.genAttrs preferences (_: lib.mkOverride 1250 true)
        );
      };
    };
  };
}
