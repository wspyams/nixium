{
  specs,
  containers ? { },
}:
{ config, lib, ... }:
let
  inherit (lib) mkOption types;

  optional =
    type: description:
    mkOption {
      type = types.nullOr type;
      default = null;
      inherit description;
    };

  access = ''

    With this, configuration files of the package, such as those in `extraPrefsFiles`, run with full
    access to the browser.
  '';

  theme = {
    options = {
      colors = mkOption {
        type = types.addCheck (types.listOf (types.strMatching "#[0-9A-Fa-f]{6}")) (
          colors: lib.length colors <= 3
        );
        default = [ ];
        example = [
          "#ff8800"
          "#884400"
        ];
        description = "Up to three colors, the main one first. Without any, it is the color of the browser.";
      };
      opacity = mkOption {
        type = types.numbers.between 0 1;
        default = 0.5;
        description = "How strong the colors are.";
      };
      texture = mkOption {
        type = types.numbers.between 0 1;
        default = 0;
        description = "How strong the texture is.";
      };
      textureType = mkOption {
        type = types.enum [
          "grain"
          "sand"
          "denim"
          "tweed"
        ];
        default = "grain";
        description = "The texture.";
      };
    };
  };

  workspace =
    { name, ... }:
    {
      options = {
        name = mkOption {
          type = types.str;
          default = name;
          defaultText = lib.literalMD "the name of the attribute";
          description = "The name to show. Another name does not change the tabs.";
        };
        icon = optional types.str ''
          An emoji, or the address of an icon of Zen, such as
          `chrome://browser/skin/zen-icons/selectable/briefcase.svg`.
        '';
        container = optional (types.enum (lib.attrNames (containers // config.containers))) ''
          Which of `containers` new tabs open in.
        '';
        theme = optional (types.submodule theme) "The colors.";
        position = optional types.int ''
          Those with a position come first, from the lowest to the highest. The others keep their order.
        '';
      };
    };

  mod =
    { name, ... }:
    {
      options = {
        name = mkOption {
          type = types.str;
          default = name;
          defaultText = lib.literalMD "the name of the attribute";
          description = ''
            The name to show. A style sheet can depend on it, if the mod has preferences with a list of
            choices.
          '';
        };
        src = mkOption {
          type = types.path;
          example = lib.literalExpression "./my-mod";
          description = ''
            Directory with the `chrome.css` of the mod, and its `preferences.json` if it has one, as in
            the store of Zen. Other files are not used.
          '';
        };
        preferences = mkOption {
          type = types.attrsOf (
            types.oneOf [
              types.bool
              types.str
            ]
          );
          default = { };
          description = "Preferences of the mod, by the `property` in its `preferences.json`.";
        };
      };
    };

  shortcut = {
    options = {
      key = mkOption {
        # More than one byte can be one character
        type = types.nullOr (types.strMatching "[!-~]|[^ -~]+|VK_[A-Z0-9_]+");
        example = "VK_F2";
        description = ''
          The character, or the name of another key: `VK_F2`, `VK_LEFT`, `VK_PAGE_UP`, `VK_RETURN`. With
          `shift`, it is the character that this gives, such as `!`. `null` turns the shortcut off.
        '';
      };
      modifiers = mkOption {
        type = types.listOf (
          types.enum [
            "alt"
            "ctrl"
            "meta"
            "shift"
          ]
        );
        default = [ ];
        description = "The keys to hold.";
      };
    };
  };
in
{
  options = {
    workspaces = mkOption {
      type = types.nullOr (types.attrsOf (types.submodule workspace));
      default = null;
      example.work = {
        name = "Work";
        icon = "💼";
      };
      description = ''
        Workspaces. What you change about them in the browser lasts until it starts again, except for
        what is not set here. The attribute belongs to the tabs: with another one you get a new
        workspace.

        Your own workspaces stay, and one with the same name is used, with its tabs. One that you remove
        here goes away only if it is empty, nothing refers to it and you did not change it. `{ }` does
        that for the last one.
      ''
      + access;
    };

    mods = mkOption {
      type = types.nullOr (types.attrsOf (types.submodule mod));
      default = null;
      description = ''
        Mods, which change the interface with CSS. They stay as they are in the Nix store: Zen does not
        update them. Such CSS runs in the browser's own interface, so look at what you add.

        Those that you installed in the browser stay. One that you remove here is uninstalled, `{ }`
        does that for the last one.
      ''
      + access;
    };

    keyboardShortcuts = mkOption {
      type = types.nullOr (
        types.submodule {
          options = lib.genAttrs specs.keys (
            id:
            optional (types.submodule shortcut) "The keys for `${id}`. Zen shows what it does in its settings."
          );
        }
      );
      default = null;
      example.zen-compact-mode-toggle = {
        key = "s";
        modifiers = [
          "ctrl"
          "alt"
        ];
      };
      description = ''
        Keyboard shortcuts. Those that you change in the browser last until it starts again. What a
        shortcut was before comes back when you remove it here, `{ }` does that for the last one.
      ''
      + access;
    };
  };
}
