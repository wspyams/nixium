{
  areas,
  browser,
  byId,
  catalog,
  extension,
  extensionIndex,
  json,
  lib,
}:
let
  inherit (lib) mkOption types;
  inherit (import ./settings.nix { inherit lib json; }) mkSettings;
  allContents = import ./contents { inherit lib; };

  describe =
    name: id:
    "${name}, from <${
      {
        chromium = "https://chromewebstore.google.com/detail/${id}";
        firefox = "https://addons.mozilla.org/firefox/addon/${id}/";
      }
      .${browser.engine}
    }>.";

  isWritten = known: lib.elem known.storage areas;
  isAvailable = known: known.ids.${browser.engine} != null;
  idOf = known: known.ids.${browser.engine};

  place =
    known: settings:
    let
      declared = lib.filterAttrsRecursive (_: value: value != null) settings;
      records = lib.mapAttrs' (
        name: value: lib.nameValuePair (known.record.prefix + name) { ${known.record.value} = value; }
      ) declared;
      specs = (lib.importJSON known.data).settings;
      toFlags =
        name: chosen:
        let
          flags = specs.${name}.options;
          sum = lib.foldlAttrs (
            sum: flag: isOn:
            if isOn then sum + flags.${flag}.flag else sum
          ) 0;
        in
        [
          (sum (lib.mapAttrs (_: flag: flag.default) flags // chosen))
          (sum (lib.mapAttrs (_: _: true) chosen))
        ];
      withFlags =
        declared
        // lib.mapAttrs (name: _: toFlags name declared.${name}) (lib.intersectAttrs declared known.flags);
      values = lib.setAttrByPath known.path (if known.record.value == null then withFlags else records);
    in
    if declared == { } then
      { }
    else if known.storage == "managed" then
      { settings = values; }
    else if known.storage == "localStorage" then
      { websites.${known.website}.localStorage = values; }
    else
      { storage = lib.recursiveUpdate known.fixed { ${known.storage} = values; }; };

  named =
    name: known:
    { config, options, ... }:
    let
      contents = lib.filterAttrs (_: contents: lib.elem contents.storage areas) (
        lib.intersectAttrs { ${name} = null; } allContents
      );
      contentOptions = lib.concatMapAttrs (_: contents: contents.options) contents;
      stored = lib.mapAttrsToList (_: contents: {
        ${contents.storage} = contents.toStorage config;
      }) contents;
    in
    {
      imports = [ extension ] ++ lib.optionals (!isWritten known) byId;
      options = {
        enable = lib.mkEnableOption known.name;
        # Long, so that no error takes it for what somebody meant to write
        addedToEntryOfId = mkOption {
          type = types.listOf types.raw;
          internal = true;
          readOnly = true;
          description = "What this adds to the entry of the ID.";
        };
      }
      // lib.optionalAttrs (isWritten known) {
        settings = mkSettings (lib.importJSON known.data).settings (
          "Settings of ${known.name}." + lib.optionalString (known.note != null) " ${known.note}"
        );
      }
      // contentOptions;
      # With their own priorities, so that an entry by ID with another value is a conflict
      config.addedToEntryOfId = [
        (lib.mapAttrs (_: option: lib.mkOverride option.highestPrio option.value) (
          removeAttrs options (
            [
              "_module"
              "addedToEntryOfId"
              "enable"
              "settings"
              "storage"
            ]
            ++ lib.attrNames contentOptions
          )
        ))
        (
          if isWritten known then
            place known config.settings
          else
            { storage = lib.filterAttrs (_: values: values != null) config.storage; }
        )
      ]
      ++ map (storage: { storage = lib.filterAttrs (_: values: values != { }) storage; }) stored;
    };

  unavailable = mkOption {
    type = types.attrsOf types.anything;
    default = { };
    visible = false;
    description = "Not available for this browser.";
  };

  names =
    { options, ... }:
    {
      options = lib.mapAttrs (
        name: known:
        if isAvailable known then
          mkOption {
            type = types.submodule (named name known);
            # A manual would list all settings again for every browser
            visible = "shallow";
            description =
              describe known.name (idOf known)
              + lib.optionalString (!isWritten known) (
                if
                  lib.elem known.storage [
                    "indexedDB"
                    "localStorage"
                  ]
                  && browser.engine == "chromium"
                then
                  " Only the unsafe modules have `settings` for it."
                else
                  " It has no `settings`, because nixium does not write to where it keeps them."
              );
          }
        else
          unavailable
      ) catalog;

      config = lib.mapAttrs' (
        name: known:
        let
          # `config` has the entries by ID too, which depend on this
          option = options.${name};
          # Without this, each one that nobody uses would be evaluated
          enabled = option.isDefined && option.value.enable;
        in
        lib.nameValuePair (idOf known) (lib.mkIf enabled (lib.mkMerge option.value.addedToEntryOfId))
      ) (lib.filterAttrs (_: isAvailable) catalog);
    };

  byKey.options = {
    enable = mkOption {
      type = types.nullOr types.bool;
      default = null;
      description = ''
        Whether to install the extension. An entry by ID does so without it, unless this is `false`.
      '';
    };
    settings = mkOption {
      type = types.attrsOf types.anything;
      default = { };
      description = ''
        Managed storage: policies for the extension, if it supports them. Others need `storage`.
      '';
    };
    websites = mkOption {
      type = types.attrsOf (types.attrsOf (types.attrsOf json.type));
      default = { };
      internal = true;
      description = "Settings that the extension keeps on websites.";
    };
  };
  freeform = types.submodule (
    [
      extension
      byKey
    ]
    ++ byId
  );
  type = types.submodule {
    imports = [ names ];
    freeformType = types.attrsOf freeform;
  };

  # Editors ask a type for its options, and get the names in the index from this. As real options
  # they would be evaluated for everybody, and a manual would list them all
  withIndex =
    type:
    type
    // {
      getSubOptions =
        prefix:
        lib.mapAttrs (
          name: known:
          mkOption {
            type = freeform;
            description = describe known.name known.${browser.engine};
            visible = false;
          }
          // {
            loc = prefix ++ [ name ];
            declarations = [ ];
          }
        ) (lib.filterAttrs (_: known: known ? ${browser.engine}) extensionIndex)
        // type.getSubOptions prefix;
      substSubModules = modules: withIndex (type.substSubModules modules);
    };

  isId =
    types.strMatching
      {
        chromium = "[a-p]{32}";
        firefox = ".*@.*|\\{.*}";
      }
      .${browser.engine};

  find =
    name:
    let
      similar = lib.filter (lib.strings.levenshteinAtMost 2 name) (
        lib.attrNames catalog ++ lib.attrNames extensionIndex
      );
    in
    extensionIndex.${name} or (throw (
      "`extensions.${name}` is neither an ID nor a name that nixium knows"
      + lib.optionalString (similar != [ ]) ", did you mean `${lib.head similar}`?"
    ));

  notAvailable =
    name: title: instead:
    "${title} is not available for ${browser.name}, so remove `extensions.${name}`"
    + lib.optionalString (instead != null) " or use `extensions.${instead}`";

  toId =
    name:
    let
      known = if catalog ? ${name} then catalog.${name} // catalog.${name}.ids else find name;
      id = known.${browser.engine} or null;
    in
    if isId.check name then
      name
    else if id == null then
      throw (notAvailable name known.name known.instead or null)
    else
      id;

  # Merging them would ignore that one of them could be a mistake
  single =
    id: same:
    lib.throwIf (lib.length same > 1) "${
      lib.concatMapStringsSep " and " (entry: "`extensions.${entry.key}`") same
    } are the same extension, so use one of them" (lib.head same).value;
in
{
  profile = {
    type = types.attrsOf (types.submodule byId);
    default = { };
    apply =
      extensions:
      lib.mapAttrs single (
        lib.groupBy (entry: toId entry.key) (
          lib.mapAttrsToList (key: value: { inherit key value; }) extensions
        )
      );
  };

  all = {
    type = withIndex type;
    default = { };

    apply =
      extensions:
      let
        entries = lib.mapAttrsToList (
          key: entry:
          let
            id = toId key;
          in
          {
            inherit key id;
            enable = lib.seq id (if entry.enable == null then isId.check key else entry.enable);
            value = removeAttrs entry ([ "enable" ] ++ lib.optional (entry.websites == { }) "websites");
          }
        ) (removeAttrs extensions (lib.attrNames catalog));
        checkAvailable =
          name: known:
          lib.throwIf (!isAvailable known && extensions.${name}.enable or false) (
            notAvailable name known.name known.instead
          );
        byId = lib.groupBy (entry: entry.id) (lib.filter (entry: entry.enable) entries);
      in
      lib.pipe (lib.mapAttrs single byId) (lib.attrValues (lib.mapAttrs checkAvailable catalog));
  };
}
