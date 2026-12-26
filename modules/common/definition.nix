{ lib, ... }:
let
  inherit (lib) mkOption types;
  optional =
    type: description:
    mkOption {
      type = types.nullOr type;
      default = null;
      inherit description;
    };
  bySetting =
    type: description:
    mkOption {
      type = types.attrsOf type;
      default = { };
      inherit description;
    };
  names =
    description:
    mkOption {
      type = types.listOf types.str;
      default = [ ];
      inherit description;
    };
  file = types.strMatching "([A-Za-z0-9_@-][A-Za-z0-9_.@-]*/)*[A-Za-z0-9_@-][A-Za-z0-9_.@-]*";
in
{
  options = {
    name = mkOption {
      type = types.strMatching "[^`\n]+";
      description = "The name that people know the extension by.";
    };
    ids = {
      chromium = optional (types.strMatching "[a-p]{32}") "The ID in the Chrome Web Store.";
      firefox = optional (types.strMatching "[A-Za-z0-9_.@{}-]+") "The ID in the manifest for Firefox.";
    };
    instead = optional types.str "What to use where the extension is not available.";

    repository = optional (types.strMatching "[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+") ''
      The GitHub repository to read. Without it, the package at addons.mozilla.org is read, which only
      works if its code is not minified.
    '';
    tag = mkOption {
      type = types.strMatching "[A-Za-z0-9_.{}-]+";
      default = "v{version}";
      description = "The tag of a version, or a commit.";
    };
    schema = optional file "The schema of the managed storage.";
    defaults = optional file "The script with the default settings.";
    object = optional types.str ''
      What the default settings are called there. `default` is the default export, and `storage.sync.get`
      stands for those in such a call.
    '';
    type = optional types.str "The TypeScript type of the settings, if the object does not name it.";

    storage =
      optional
        (types.enum [
          "indexedDB"
          "local"
          "localStorage"
          "managed"
          "sync"
        ])
        ''
          Where the extension reads its settings. Without it, or where nixium does not write to it, there
          are no options for them.
        '';
    website = optional (types.strMatching "https://[a-z0-9.-]+") ''
      The origin of the website that has the settings, for `localStorage`.
    '';
    path = names "The keys in the storage that the settings are under.";
    record = {
      prefix = mkOption {
        type = types.str;
        default = "";
        description = "What the key of each setting starts with, if each has a record of its own.";
      };
      value = optional types.str "What the value is called in such a record.";
    };
    fixed = mkOption {
      # Without secrets, which would let a definition read files
      type = types.attrsOf (import ./values.nix { inherit lib; }).object;
      default = { };
      description = "Values, by storage, that the settings need to have an effect.";
    };

    note = optional types.str "What a user has to know before declaring any of the settings.";

    partial = names ''
      Objects whose missing parts the extension fills in. All parts of the others have to be declared.
    '';
    flags = bySetting types.str ''
      What the object is called that has the names of flags, for a setting that is a list of two
      numbers: the flags, and which of them are not left to the extension.
    '';
    omit = names "Settings to leave out: counters, state, and what does not work when declared.";
    types =
      bySetting
        (types.enum [
          "boolean"
          "integer"
          "number"
          "string"
          "strings"
        ])
        "Types that the defaults do not show. Without a source to read, these and `values` are the settings.";
    values = bySetting (types.either (types.listOf types.str) (types.attrsOf types.int)) ''
      The allowed values, or names for numbers.
    '';
    descriptions = bySetting types.str "Our own words. Never copy them from the extension.";
  };
}
