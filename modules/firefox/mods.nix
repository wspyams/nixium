{ lib, pkgs }:
let
  inherit (lib) mkOption types;
  inherit
    (import ../common/settings.nix {
      inherit lib;
      json = pkgs.formats.json { };
    })
    mkSettings
    ;

  store = (lib.importJSON ../../data/mods.json).mods;

  fileOf =
    known: name: hash:
    pkgs.fetchurl {
      url = "https://raw.githubusercontent.com/zen-browser/theme-store/${known.commit}/themes/${known.id}/${name}";
      inherit hash;
    };
  packageOf =
    key: known:
    pkgs.runCommandLocal "zen-mod-${key}-${known.version}"
      {
        meta = {
          homepage = "https://zen-browser.app/mods/${known.id}";
          license = lib.licenses.cc-by-nc-sa-40;
        };
      }
      ''
        mkdir "$out"
        ${lib.concatStrings (
          lib.mapAttrsToList (name: hash: ''
            cp ${fileOf known name hash} "$out/${name}"
          '') known.files
        )}
      '';

  specOf =
    preference:
    preference
    // lib.optionalAttrs (preference ? values) {
      # The default of some is not one of the choices
      values = map (value: {
        inherit value;
        caption = "";
      }) (lib.unique (preference.values ++ lib.optional (preference ? default) preference.default));
    };

  mod =
    { config, name, ... }:
    let
      isOwn = config.src != null;
    in
    {
      options = {
        enable = mkOption {
          type = types.nullOr types.bool;
          default = if isOwn then true else null;
          defaultText = lib.literalMD "`true` with `src`";
          description = ''
            Whether to install the mod. In `profileSettings`, `null` is what all profiles have.
          '';
        };
        name = mkOption {
          type = types.str;
          default = store.${name}.name or name;
          defaultText = lib.literalMD "the name in the store, or that of the attribute";
          description = ''
            The name to show. A style sheet can depend on it, if the mod has preferences with a list of
            choices.
          '';
        };
        src = mkOption {
          type = types.nullOr types.path;
          default = null;
          example = lib.literalExpression "./my-mod";
          description = ''
            Directory with the `chrome.css` of the mod, and its `preferences.json` if it has one, instead
            of a mod of the store. Other files are not used.
          '';
        };
        preferences =
          if !isOwn && store ? ${name} then
            mkSettings (lib.mapAttrs (_: specOf) store.${name}.preferences or { }) "Preferences of the mod."
          else
            mkOption {
              type = types.attrsOf (
                types.oneOf [
                  types.bool
                  types.str
                ]
              );
              default = { };
              description = ''
                Preferences of the mod, by the `property` in its `preferences.json`. Those of a mod of the
                store have types.
              '';
            };
      };
    };

  find =
    name:
    let
      similar = lib.filter (lib.strings.levenshteinAtMost 2 name) (lib.attrNames store);
      known =
        store.${name} or (throw (
          "`mods.${name}` is not in the store of Zen as nixium knows it, and has no `src`"
          + lib.optionalString (similar != [ ]) ", did you mean `${lib.head similar}`?"
        ));
    in
    lib.throwIf (!known ? commit)
      "The store of Zen does not have ${known.name} anymore, so remove `mods.${name}` or give it a `src`"
      known;
in
mkOption {
  type = types.nullOr (types.attrsOf (types.submodule mod));
  default = null;
  example.customize-font-size = {
    enable = true;
    preferences."cfs.font.size.tabbar.tabs" = "20px";
  };
  description = ''
    Mods, which change the interface with CSS: those of the [store of Zen](https://zen-browser.app/mods),
    by [these names](https://github.com/wspyams/nixium/blob/main/data/mods.json), or your own with `src`.

    Those of the store are under the license CC BY-NC-SA 4.0, which does not allow commercial use, so
    they need `nixpkgs.config.allowUnfree` or an `allowUnfreePredicate` for `zen-mod-<name>`. Each stays
    at the version that nixium has, with its hash, and Zen does not update it. Such CSS runs in the
    browser's own interface, so look at what you add.

    Those that you installed in the browser stay. One that you remove here is uninstalled, `{ }` does
    that for the last one.

    With this, configuration files of the package, such as those in `extraPrefsFiles`, run with full
    access to the browser.
  '';
  apply = lib.mapNullable (
    lib.mapAttrs (
      name: mod:
      if mod.src != null then mod else lib.seq (find name) (mod // { src = packageOf name (find name); })
    )
  );
}
