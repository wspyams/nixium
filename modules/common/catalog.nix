{ lib, config, ... }:
let
  read = import ./read-definition.nix { inherit lib; };

  catalogOf =
    read: files:
    lib.listToAttrs (
      map (
        file:
        let
          name = lib.removeSuffix ".nix" (baseNameOf file);
        in
        lib.nameValuePair name (read file // { data = dirOf file + "/${name}.json"; })
      ) files
    );

  # Those here are plain data, which `generator` checks. To do so again would take long
  defaults = read { name = "-"; };
  readChecked = file: lib.recursiveUpdate defaults (import file);

  catalog = catalogOf readChecked (
    lib.mapAttrsToList (name: _: ../../extensions + "/${name}") (
      lib.filterAttrs (name: type: type == "regular" && lib.hasSuffix ".nix" name) (
        builtins.readDir ../../extensions
      )
    )
  );
  others = catalogOf read config.programs.nixium.extensionDefinitions;
  same = lib.attrNames (lib.intersectAttrs catalog others);
in
{
  options.programs.nixium.extensionDefinitions = lib.mkOption {
    type = lib.types.listOf lib.types.path;
    default = [ ];
    example = lib.literalExpression "[ ./simple-translate.nix ]";
    description = ''
      Definitions of extensions that nixium does not know. Each adds the name of its file to the
      `extensions` of every browser. `nix run github:wspyams/nixium#extension` writes them.
    '';
  };

  config._module.args = {
    catalog = lib.throwIf (same != [ ]) ''
      `extensionDefinitions`: nixium has its own definition of ${lib.concatStringsSep ", " same}, so
      give your file another name
    '' (catalog // others);
    extensionIndex = lib.importJSON ../../data/extensions.json;
  };
}
