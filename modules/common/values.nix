{ lib }:
let
  inherit (lib) mkOption types;

  isSecret = value: lib.isAttrs value && value ? _secret;
  # `externalPath` only looks at how the path starts
  isOutsideStore =
    path:
    let
      parts = lib.filter (part: part != "" && part != ".") (lib.splitString "/" path);
    in
    !lib.elem ".." parts
    && !lib.hasPrefix "${builtins.storeDir}/" "/${lib.concatStringsSep "/" parts}/";
  secret = types.submodule {
    options._secret = mkOption {
      type = types.addCheck types.externalPath isOutsideStore;
      description = "The file with the value.";
    };
  };
  objectOf = value: types.addCheck (types.attrsOf value) (value: !isSecret value);
  valueWith =
    description: others:
    let
      value =
        types.nullOr (
          types.oneOf (
            others
            ++ [
              types.bool
              types.int
              types.float
              types.str
              types.path
              (objectOf value)
              (types.listOf (valueWith "JSON value" [ ]))
            ]
          )
        )
        // {
          inherit description;
        };
    in
    value;

  value = valueWith "JSON value" [ ];
in
{
  inherit secret value;
  object = objectOf value;
  objectWithSecrets = objectOf (
    valueWith "JSON value or secret" [ (types.addCheck secret isSecret) ]
  );
}
