# What some extensions hold besides their settings, by the name of the extension. Each has the storage
# that it needs, its options, and what these become there
{ lib }:
let
  inherit (lib) mkOption types;

  helpers = {
    idOption =
      name: description:
      mkOption {
        type = types.ints.positive;
        # From the name, so that a new entry does not move the others
        default = lib.max 1 (lib.fromHexString (lib.substring 0 7 (builtins.hashString "sha256" name)));
        defaultText = lib.literalMD "a number made from the name";
        inherit description;
      };

    byId =
      what: entries:
      let
        same = lib.filter (names: lib.length names > 1) (
          lib.attrValues (lib.groupBy (name: toString entries.${name}.id) (lib.attrNames entries))
        );
      in
      lib.throwIf (same != [ ])
        "${what} ${lib.concatMapStringsSep " and " (name: "`${name}`") (lib.head same)} have the same `id`"
        (lib.mapAttrs' (_: entry: lib.nameValuePair (toString entry.id) entry) entries);

    headerOf =
      kind: file: code:
      let
        after = lib.splitString "==${kind}==" code;
        header = lib.splitString "==/${kind}==" (lib.elemAt after 1);
      in
      lib.throwIf (lib.length after < 2 || lib.length header < 2)
        "${toString file} has no `==${kind}==` header"
        (map lib.trim (lib.splitString "\n" (lib.head header)));
  };
in
lib.mapAttrs (_: file: import file { inherit helpers lib; }) {
  stylus = ./stylus.nix;
  violentmonkey = ./violentmonkey.nix;
}
