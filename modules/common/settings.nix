{
  lib,
  json,
  integer ? lib.types.int,
}:
let
  inherit (lib) mkOption types;

  baseTypes = {
    boolean = types.bool;
    inherit integer;
    number = types.number;
    string = types.str;
    strings = types.listOf types.str;
    list = types.listOf json.type;
    object = types.attrsOf json.type;
    any = json.type;
  };

  toType =
    spec:
    if spec ? names then
      types.coercedTo (types.enum (lib.attrNames spec.names)) (name: spec.names.${name}) (rawType spec)
    else
      rawType spec;

  rawType =
    spec:
    let
      enum = types.enum (map (v: v.value) spec.values);
    in
    if spec ? items then
      (if spec.type == "list" then types.listOf else types.attrsOf) (toType spec.items)
    else if spec ? options then
      types.submodule { options = mkOptions spec.options; }
    else if spec ? either then
      types.oneOf (map toType spec.either)
    else if !(spec ? values) then
      baseTypes.${spec.type}
    else if spec.type == "strings" then
      types.listOf enum
    else
      enum;

  toOption =
    spec:
    mkOption (
      if spec.required or false then
        { type = toType spec; }
      else
        {
          type = types.nullOr (toType spec);
          default = null;
        }
    )
    // {
      description = lib.concatStringsSep "\n\n" (
        lib.optional (spec ? caption) spec.caption
        ++ lib.optional (spec ? default) "Default in the browser: `${builtins.toJSON spec.default}`"
        ++ lib.optional (spec ? values) (
          lib.concatMapStringsSep "\n" (
            v: "- `${builtins.toJSON v.value}`" + lib.optionalString (v.caption != "") ": ${v.caption}"
          ) spec.values
        )
        ++ lib.optional (spec ? names) (
          "Names: "
          + lib.concatMapStringsSep ", " (name: "`\"${name}\"` (${toString spec.names.${name}})") (
            lib.attrNames spec.names
          )
        )
      );
    };

  mkOptions = lib.mapAttrs (_: toOption);
in
{
  inherit mkOptions toOption toType;

  mkAliases =
    { policies, aliases, ... }:
    { config, options, ... }:
    {
      options = lib.mapAttrs (
        _: alias:
        mkOption {
          type = types.nullOr types.bool;
          default = null;
          description = "${
            lib.optionalString (policies.${alias.policy} ? caption) "${policies.${alias.policy}.caption} "
          }Sets `${alias.policy}`.";
        }
      ) aliases;
      config = lib.mapAttrs' (
        name: alias:
        lib.nameValuePair alias.policy (
          lib.mkIf (config.${name} != null) (
            lib.mkDerivedConfig options.${name} (value: value != alias.inverted)
          )
        )
      ) aliases;
    };

  mkSettings =
    specs: description:
    mkOption {
      type = types.submodule { options = mkOptions specs; };
      default = { };
      inherit description;
    };

  mkExtra =
    description:
    mkOption {
      type = types.attrsOf json.type;
      default = { };
      inherit description;
    };

  mkInternal =
    type:
    mkOption {
      inherit type;
      internal = true;
      readOnly = true;
    };
}
