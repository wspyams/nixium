{ lib, specs }:
let
  prefix = lib.findFirst (name: specs.preferences ? "${name}.containers.enabled") null [
    "brave"
    "helium"
  ];

  colors = {
    blue = "1a73e8";
    cyan = "007b83";
    gray = "5f6368";
    green = "188038";
    orange = "fa903e";
    pink = "d01884";
    purple = "a142f4";
    red = "d93025";
    yellow = "f9ab00";
  };
  icons = {
    fingerprint = 0;
    briefcase = 1;
    cart = 2;
    social = 3;
    events = 4;
    dollar = 5;
    star = 6;
    vacation = 7;
    school = 8;
    private = 9;
    messaging = 10;
  };
in
{
  inherit prefix;

  modules = lib.optional (prefix != null) (
    lib.modules.importApply ../common/containers.nix {
      colors = lib.attrNames colors;
      icons = lib.attrNames icons;
      preferences = [ "${prefix}.containers.enabled" ];
      note = ''

        Those that the browser starts with go away, unless you have used them.
      ''
      + lib.optionalString (specs.preferences ? "${prefix}.containers.list") ''

        `preferences."${prefix}.containers.list"` excludes this. It replaces all containers, and
        the browser deletes the data of those that are not in it.
      '';
    }
  );

  # As the browser stores them. An ID can only have letters, digits and dashes, and a new one starts
  # with this
  toStored = lib.mapAttrs (
    key: container: {
      id = builtins.hashString "sha256" key;
      inherit (container) name;
      icon = icons.${container.icon};
      # Opaque, as a signed number
      background_color = lib.fromHexString "ff${colors.${container.color}}" - 4294967296;
    }
  );
}
