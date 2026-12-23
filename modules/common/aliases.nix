{ lib, policies }:
let
  aliasOf =
    policy:
    let
      suffix = builtins.match "(.+)(Enabled|Disabled|Allowed)" policy;
      prefix = builtins.match "(Enable|Disable|Allow)([A-Z].+)" policy;
      alias = name: word: {
        inherit name;
        value = {
          inherit policy;
          inverted = lib.hasPrefix "Disable" word;
        };
      };
    in
    if suffix != null then
      [ (alias (lib.head suffix) (lib.last suffix)) ]
    else if prefix != null then
      [ (alias (lib.last prefix) (lib.head prefix)) ]
    else
      [ ];
in
removeAttrs (lib.listToAttrs (
  lib.concatMap aliasOf (lib.attrNames (lib.filterAttrs (_: spec: spec.type == "boolean") policies))
)) (lib.attrNames policies)
