{ specs }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
  json = pkgs.formats.json { };
  inherit (import ../common/settings.nix { inherit lib json; }) mkOptions toOption;

  pathOf = feature: lib.splitString "." feature.option;
  declared = lib.filterAttrs (_: value: value != null);

  valueOf =
    isWhole: spec: value:
    if value == null then
      if isWhole then spec.default or null else null
    else if spec ? items then
      (if lib.isList value then map else f: lib.mapAttrs (_: f)) (valueOf true spec.items) value
    else if spec ? options then
      let
        values = declared (lib.mapAttrs (name: valueOf isWhole spec.options.${name}) value);
      in
      if values == { } && !isWhole then null else values
    else
      value;
in
{
  options =
    lib.foldl' lib.recursiveUpdate
      {
        features = mkOption {
          type = types.attrsOf json.type;
          internal = true;
          readOnly = true;
          description = "The settings of the features, by preference.";
        };
      }
      (
        map (
          feature:
          lib.setAttrByPath (pathOf feature) (
            if feature ? options then mkOptions feature.options else toOption feature
          )
        ) (lib.attrValues specs.features)
      );

  config.features = declared (
    lib.mapAttrs (
      _: feature:
      let
        value = lib.getAttrFromPath (pathOf feature) config;
      in
      valueOf false feature (
        if feature ? options then lib.intersectAttrs feature.options value else value
      )
    ) specs.features
  );
}
