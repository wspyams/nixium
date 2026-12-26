{
  engineOptions ? { },
  keyword,
  replaces ? "",
  suggestions ? "",
}:
{ lib, ... }:
let
  inherit (lib) mkOption types;

  engine =
    { name, ... }:
    {
      options = {
        name = mkOption {
          type = types.str;
          default = name;
          defaultText = lib.literalMD "the name of the attribute";
          example = "NixOS packages";
          description = "The name to show.${replaces}";
        };
        keyword = mkOption {
          type = keyword;
          default = name;
          defaultText = lib.literalMD "the name of the attribute";
          description = "What to type in front of a search to use this engine for it.";
        };
        url = mkOption {
          type = types.strMatching ".*[{]searchTerms[}].*";
          example = "https://search.nixos.org/packages?query={searchTerms}";
          description = "The address of a search, with `{searchTerms}` for what you type.";
        };
        suggestUrl = mkOption {
          type = types.nullOr types.str;
          default = null;
          example = "https://duckduckgo.com/ac/?q={searchTerms}&type=list";
          description = "Where suggestions come from, with `{searchTerms}` for what you type.${suggestions}";
        };
      }
      // engineOptions;
    };
in
{
  options.search.engines = mkOption {
    type = types.attrsOf (types.submodule engine);
    default = { };
    example.nix = {
      name = "NixOS packages";
      url = "https://search.nixos.org/packages?query={searchTerms}";
    };
    description = "Search engines to add to those of the browser and your own.";
  };
}
