{
  after,
  before,
  nixpkgs,
}:
let
  pkgs = import nixpkgs { system = "x86_64-linux"; };
  inherit (pkgs) lib;

  # Something of which only the change matters
  hidden = name: value: "${name} ${builtins.hashString "sha256" (builtins.toJSON value)}";
  isHidden = line: lib.match "(.*) [0-9a-f]{64}" line;

  read =
    repository:
    let
      optionsOf = option: option.type.getSubOptions [ ];
      evaluate =
        settings:
        lib.evalModules {
          specialArgs = { inherit pkgs; };
          modules = [
            (import (repository + "/modules/common") (import repository).sources)
            settings
          ];
        };
      browsers = lib.intersectAttrs (import (repository + "/browsers") { inherit lib; }) (
        lib.mapAttrs (_: optionsOf)
          (evaluate (repository + "/modules/chromium/unsafe.nix")).options.programs.nixium
      );

      describe =
        prefix: options:
        lib.concatMap (
          option:
          lib.optional (option.visible != false && !option.internal) {
            name = prefix + option.name;
            value =
              let
                # A default or a value in the browser
                isFact = line: lib.hasPrefix "Default in the browser: " line || lib.hasPrefix "- `" line;
                description = lib.partition isFact (lib.splitString "\n" option.description);
              in
              [ "type: ${option.type}" ]
              ++ lib.optional (option ? default) "default: ${option.default.text}"
              ++ description.right
              ++ [ (hidden "description" description.wrong) ];
          }
        ) (lib.optionAttrSetToDocList options)
        # A manual leaves these out, because they are the same for many browsers
        ++ lib.concatLists (
          lib.mapAttrsToList (
            name: extension:
            lib.optionals (extension.visible or true == "shallow") (
              describe "extensions.${lib.strings.escapeNixIdentifier name}." (
                removeAttrs (optionsOf extension) [ "_module" ]
              )
            )
          ) (lib.optionalAttrs (options ? extensions) (optionsOf options.extensions))
        );

      # What is written with some settings, for browsers that never change themselves
      written =
        settings:
        let
          inherit
            (evaluate {
              imports = [ settings ];
              programs.nixium = lib.mapAttrs (_: _: {
                enable = true;
                package = lib.makeOverridable (arguments: pkgs.writeText "browser" (builtins.toJSON arguments)) { };
              }) browsers;
            })
            config
            ;
          values =
            prefix: set:
            lib.mapAttrs' (name: value: lib.nameValuePair "${prefix}.${name}" [ (builtins.toJSON value) ]) (
              lib.filterAttrs (_: value: value != null) set
            );
        in
        lib.mapAttrs (
          name: _:
          let
            browser = config.programs.nixium.${name};
          in
          values "policies" browser.allPolicies
          // values "preferences" (browser.preferences // browser.extraPreferences)
          // values "localState" (browser.localState or { } // browser.extraLocalState or { })
          // {
            "the program or its files" = [ (hidden "other content" browser.finalPackage.drvPath) ];
          }
        ) browsers;
    in
    {
      options = lib.mapAttrs (
        _: options:
        let
          all = lib.listToAttrs (describe "" options);
          inProfile = lib.hasPrefix "profileSettings.<name>.";
        in
        # A profile repeats most options
        lib.filterAttrs (
          name: value:
          !inProfile name || all.${lib.removePrefix "profileSettings.<name>." name} or null != value
        ) all
      ) browsers;
      nothing = written { };
      example = written (repository + "/dev/checks/systems/example.nix");
      presets = written {
        programs.nixium = lib.mapAttrs (
          _: options:
          lib.foldl' lib.recursiveUpdate { } (
            map (option: lib.setAttrByPath option.loc false) (
              lib.filter (option: option.type.name == "bool" && option.default or null == true) (
                lib.collect lib.isOption (removeAttrs options [ "_module" ])
              )
            )
          )
        ) browsers;
      };
    };
  old = read before;
  new = read after;

  # With a sign before it, no text can end the block
  mark = sign: text: "${sign} ${lib.replaceStrings [ "\n" "\r" ] [ " " " " ] text}\n";
  compare =
    part:
    let
      show =
        line:
        if isHidden line != null then
          lib.head (isHidden line)
        else if lib.stringLength line > 200 then
          lib.substring 0 200 line + "…"
        else
          line;
      lines = sign: map (line: mark sign "    ${show line}");
      entry =
        name: was: is:
        if was == null then
          mark "+" "${name}: ${show (lib.removePrefix "type: " (lib.head is))}"
        else if is == null then
          mark "-" name
        else
          mark "!" name
          + lib.concatStrings (
            lines "-" (lib.filter (line: isHidden line == null) (lib.subtractLists is was))
            ++ lines "+" (lib.subtractLists was is)
          );
      changes = lib.concatLists (
        lib.mapAttrsToList (
          browser: _:
          let
            was = old.${part}.${browser} or { };
            is = new.${part}.${browser} or { };
            isNew = name: was ? ${name} != is ? ${name};
            # Whether it came or went with the one that it is in
            isPart =
              name:
              let
                path = lib.splitString "." name;
              in
              isNew name
              && lib.any (depth: isNew (lib.concatStringsSep "." (lib.take depth path))) (
                lib.range 1 (lib.length path - 1)
              );
          in
          map
            (name: {
              inherit browser;
              text = builtins.unsafeDiscardStringContext (entry name (was.${name} or null) (is.${name} or null));
            })
            (
              lib.filter (name: was.${name} or null != is.${name} or null && !isPart name) (
                lib.attrNames (was // is)
              )
            )
        ) (old.${part} // new.${part})
      );
    in
    lib.mapAttrsToList (
      text: same:
      text
      + lib.optionalString (lib.length same != lib.length (lib.attrNames new.${part})) (
        mark "#" "    only in ${lib.concatMapStringsSep ", " (change: change.browser) same}"
      )
    ) (lib.groupBy (change: change.text) changes);

  section =
    title: part:
    let
      found = compare part;
      count = lib.length found;
      limit = 300;
    in
    if found == [ ] then
      "**${title}**: no changes\n\n"
    else
      ''
        <details${lib.optionalString (count <= 10) " open"}>
        <summary><strong>${title}</strong>: ${toString count} changed</summary>

        ```diff
        ${lib.concatStrings (lib.take limit found)}```

        </details>

      ''
      + lib.optionalString (count > limit) "Only the first ${toString limit} are shown.\n\n";
in
{
  report =
    section "Options" "options"
    + section "Written when nothing is set" "nothing"
    + section "Written for <code>dev/checks/systems/example.nix</code>" "example"
    + section "Written when all presets, such as <code>telemetry</code>, are off" "presets";
  # What a user evaluates, to measure it
  sample = new.example;
}
