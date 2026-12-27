{ helpers, lib }:
let
  inherit (lib) mkOption types;

  unquote = text: lib.head (builtins.match "[\"'`]?(.*[^\"'`]|)[\"'`]?" text);

  toOption =
    text:
    let
      parts = lib.splitString ":" (lib.removeSuffix "*" text);
    in
    {
      name = lib.head parts;
      label = lib.last parts;
      value = lib.head parts;
    };

  # What Stylus makes of `@var <type> <name> "<label>" <default>`
  toVar =
    file: chosen: line:
    let
      parts = builtins.match "@(var|advanced)[[:space:]]+([a-z]+)[[:space:]]+([^[:space:]]+)[[:space:]]+(\"[^\"]*\"|'[^']*')[[:space:]]+(.*)" line;
      type = lib.elemAt parts 1;
      name = lib.elemAt parts 2;
      text = lib.elemAt parts 4;
      list = lib.fromJSON (lib.replaceStrings [ "'" ] [ "\"" ] text);
      choices = lib.fromJSON text;
      number = lib.elemAt (lib.filter (item: !lib.isString item) list);
      options = map toOption choices;
      range = {
        default = number 0;
        min = number 1;
        max = number 2;
        step = number 3;
        units = lib.findFirst lib.isString null list;
      };
      byType = {
        checkbox.default = text;
        color.default = text;
        inherit range;
        select = {
          default = (toOption (lib.findFirst (lib.hasSuffix "*") (lib.head choices) choices)).name;
          inherit options;
        };
        text.default = unquote text;
      };
      value = chosen.${name} or null;
      isKnown = type != "select" || value == null || lib.any (option: option.name == value) options;
    in
    lib.throwIf (parts == null || !byType ? ${type} || (type == "select" && !lib.isList choices))
      "${toString file} has a variable that nixium cannot read: ${line}"
      lib.throwIfNot
      isKnown
      "${toString file}: `${name}` can only be ${
        lib.concatMapStringsSep ", " (option: option.name) options
      }"
      (
        lib.nameValuePair name (
          {
            inherit name type;
            label = unquote (lib.elemAt parts 3);
            value = if lib.isBool value then (if value then "1" else "0") else value;
          }
          // byType.${type}
        )
      );

  fromSource =
    { source, variables, ... }:
    let
      code = lib.readFile source;
      header = helpers.headerOf "UserStyle" source code;
      isVar = line: builtins.match "@(var|advanced)[[:space:]].*" line != null;
      metadata = lib.listToAttrs (
        lib.concatMap (
          line:
          let
            field = builtins.match "@([a-zA-Z]+)[[:space:]]+(.*)" line;
          in
          lib.optional (field != null && !isVar line) (lib.nameValuePair (lib.head field) (lib.last field))
        ) header
      );
      vars = lib.listToAttrs (map (toVar source variables) (lib.filter isVar header));
      unknown = lib.attrNames (removeAttrs variables (lib.attrNames vars));
    in
    lib.throwIfNot (metadata ? updateURL)
      "${toString source} has no `@updateURL`, without which Stylus never compiles it. Use `sections` instead"
      lib.throwIf
      (unknown != [ ])
      "${toString source} has no variable ${lib.concatStringsSep ", " unknown}, only ${lib.concatStringsSep ", " (lib.attrNames vars)}"
      (
        lib.filterAttrs (
          name: _:
          lib.elem name [
            "author"
            "description"
            "name"
          ]
        ) metadata
        // {
          sourceCode = code;
          # Without it, Stylus takes the style for one that was edited, and does not update it
          originalDigest = builtins.hashString "sha1" code;
          updateUrl = metadata.updateURL;
          usercssData = metadata // {
            # Every start writes the code again but leaves what Stylus compiled. With a low version,
            # Stylus takes any code whose ETag it does not know, so its updates stay.
            version = "0";
            inherit vars;
          };
        }
      );

  sites = {
    domains = "Domains, with their subdomains.";
    regexps = "Regular expressions that the whole address has to match.";
    urlPrefixes = "What addresses start with.";
    urls = "Whole addresses.";
  };
in
{
  storage = "indexedDB";

  options.styles = mkOption {
    type = types.attrsOf (
      types.submodule (
        { name, ... }:
        {
          options = {
            enable = mkOption {
              type = types.bool;
              default = true;
              description = "Whether the style is on.";
            };
            source = mkOption {
              type = types.nullOr types.path;
              default = null;
              example = lib.literalExpression "./example.user.less";
              description = ''
                A style in the UserCSS format, which needs an `@updateURL`. Stylus downloads and
                compiles it from there at its next search for updates, and only then does it show.
              '';
            };
            variables = mkOption {
              type = types.attrsOf (
                types.oneOf [
                  types.bool
                  types.int
                  types.float
                  types.str
                ]
              );
              default = { };
              example.accentColor = "mauve";
              description = "Values for each `@var` of `source`. The others keep their default.";
            };
            sections = mkOption {
              type = types.listOf (
                types.submodule {
                  options = {
                    code = mkOption {
                      type = types.str;
                      description = "Plain CSS.";
                    };
                  }
                  // lib.mapAttrs (
                    _: description:
                    mkOption {
                      type = types.listOf types.str;
                      default = [ ];
                      inherit description;
                    }
                  ) sites;
                }
              );
              default = [ ];
              description = "CSS and where it applies, instead of `source`. Without a place, that is everywhere.";
            };
            id = helpers.idOption name "The number that the style is stored under, as a negative one.";
          };
        }
      )
    );
    default = { };
    example = lib.literalExpression ''
      {
        "No underlines".sections = [
          {
            code = "a { text-decoration: none; }";
            domains = [ "example.org" ];
          }
        ];
      }
    '';
    description = ''
      Alpha: styles, by their name, or by one of your choice for those with `source`. This writes an
      internal format of Chromium, as `storage.indexedDB` does. A style that is over 64 KiB compressed,
      with what Stylus compiled, holds back all others.
    '';
  };

  toStorage =
    { styles, ... }:
    let
      toStyle =
        name: style:
        lib.throwIf ((style.source == null) == (style.sections == [ ]))
          "The style `${name}` needs either `source` or `sections`"
          ({
            inherit (style) id;
            value = {
              enabled = style.enable;
            }
            // (
              if style.source != null then
                fromSource style
              else
                {
                  inherit name;
                  sections = map (lib.filterAttrs (_: value: value != [ ])) style.sections;
                }
            );
          });
      stored = lib.mapAttrs' (id: style: lib.nameValuePair "-${id}" style.value) (
        helpers.byId "The styles" (lib.mapAttrs toStyle styles)
      );
    in
    lib.optionalAttrs (stored != { }) { stylish.styles = stored; };
}
