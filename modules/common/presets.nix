{
  id,
  overruled,
  presets,
  sets,
  vendors,
}:
{ config, lib, ... }:
let
  isOn =
    key: off:
    lib.any
      (
        set:
        !lib.elem (set.${key} or null) [
          null
          off
        ]
      )
      (
        [
          config.policies
          config.extraPolicies
          (config.localState or { })
          (config.extraLocalState or { })
        ]
        ++ lib.concatMap (settings: [
          settings.preferences
          settings.extraPreferences
        ]) ([ config ] ++ lib.attrValues config.profileSettings)
      );

  # Weaker than `mkDefault`, stronger than the default of an option
  turnOff =
    prefix:
    lib.mapAttrs (
      name: value:
      let
        key = prefix + name;
      in
      if lib.isAttrs value then
        turnOff "${key}." value
      else
        lib.mkIf (!lib.any lib.id (lib.mapAttrsToList isOn (overruled.${key} or { }))) (
          lib.mkOverride 1250 value
        )
    );

  mkPreset =
    name: preset:
    let
      path = lib.splitString "." name;
      settings = lib.attrValues (lib.filterAttrs (part: _: lib.elem part (vendors ++ [ id ])) preset);
    in
    lib.optional (settings != [ ] && !lib.elem id preset.except) {
      options =
        lib.setAttrByPath path (
          lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = lib.concatStringsSep " " (
              [
                preset.description
                "`false` turns off what you do not set yourself, `true` changes nothing."
              ]
              ++ lib.optional (preset ? notes.${id}) preset.notes.${id}
            );
          }
        )
        # Inside the type, where `policies = lib.mkDefault { … }` does not replace it
        // lib.genAttrs sets (
          set:
          lib.mkOption {
            type = lib.types.submodule {
              config = lib.mkIf (!lib.getAttrFromPath path config) (
                lib.mkMerge (map (part: turnOff "" (part.${set} or { })) settings)
              );
            };
          }
        );
    };
in
{
  imports = lib.concatLists (lib.mapAttrsToList mkPreset presets);
}
