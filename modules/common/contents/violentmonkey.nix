{ helpers, lib }:
let
  inherit (lib) mkOption types;

  lists = [
    "exclude"
    "excludeMatch"
    "grant"
    "include"
    "match"
    "require"
  ];
  optionalLists = [
    "antifeature"
    "compatible"
    "connect"
    "tag"
  ];
  flags = [
    "noframes"
    "topLevelAwait"
    "unwrap"
  ];

  toKey =
    text:
    let
      parts = lib.splitString ":" text;
      words = lib.splitString "-" (lib.replaceStrings [ "_" ] [ "-" ] (lib.head parts));
      name = lib.head words + lib.concatMapStrings lib.toSentenceCase (lib.tail words);
    in
    if lib.length parts > 1 then "${name}:${lib.toLower (lib.elemAt parts 1)}" else name;

  # The same as `parseMeta` in src/background/utils/script.js of Violentmonkey
  parseMeta =
    file: code:
    let
      fields = lib.groupBy (field: field.name) (
        lib.concatMap (
          line:
          let
            field = builtins.match "//[[:space:]]*@([^[:space:]]+)(.*)" line;
          in
          lib.optional (field != null) {
            name = toKey (lib.head field);
            value = lib.trim (lib.last field);
          }
        ) (helpers.headerOf "UserScript" file code)
      );
    in
    lib.throwIf (fields ? resource)
      "${toString file} has `@resource`, which nixium cannot give to Violentmonkey"
      (
        lib.genAttrs lists (_: [ ])
        // {
          resources = { };
        }
        // lib.mapAttrs (
          name: values:
          if lib.elem name (lists ++ optionalLists) then
            map (field: field.value) values
          else if lib.elem name flags then
            true
          else
            (lib.head values).value
        ) fields
      );

  toStored =
    libraries: id: script:
    let
      code = lib.readFile script.source;
      meta = parseMeta script.source code;
      # It only downloads these when a script is installed in the browser
      missing = lib.filter (url: !lib.hasPrefix "data:" url && !libraries ? ${url}) meta.require;
    in
    lib.throwIf (missing != [ ])
      "${toString script.source} needs these in `libraries`: ${lib.concatStringsSep ", " missing}"
      {
        "scr:${id}" = {
          config = {
            enabled = if script.enable then 1 else 0;
            removed = 0;
            # The next start would undo an update
            shouldUpdate = 0;
          };
          inherit meta;
          props = {
            inherit (script) id;
            position = script.id;
          };
        };
        "code:${id}" = code;
      };
in
{
  storage = "local";

  options = {
    scripts = mkOption {
      type = types.attrsOf (
        types.submodule (
          { name, ... }:
          {
            options = {
              enable = mkOption {
                type = types.bool;
                default = true;
                description = "Whether the script runs.";
              };
              source = mkOption {
                type = types.path;
                example = lib.literalExpression "./example.user.js";
                description = "The script, with its `==UserScript==` header.";
              };
              id = helpers.idOption name ''
                The number that Violentmonkey knows the script by, and what it stores for the script.
                Those with a lower one run first.
              '';
            };
          }
        )
      );
      default = { };
      description = ''
        User scripts, by a name of your choice. They do not update by themselves, and changes in the
        browser are undone at the next start. Scripts with `@resource` do not work.
      '';
    };
    libraries = mkOption {
      type = types.attrsOf types.path;
      default = { };
      example = lib.literalExpression ''{ "https://code.jquery.com/jquery-3.7.1.min.js" = ./jquery.js; }'';
      description = "The files for each `@require` of the scripts, by its URL.";
    };
  };

  toStorage =
    { scripts, libraries, ... }:
    lib.concatMapAttrs (toStored libraries) (helpers.byId "The scripts" scripts)
    // lib.mapAttrs' (url: file: lib.nameValuePair "req:${url}" (lib.readFile file)) libraries;
}
