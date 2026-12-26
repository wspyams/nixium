{ specs }:
{ config, lib, ... }:
let
  inherit (lib) mkOption types;

  policy = if specs.policies ? ManagedFavorites then "ManagedFavorites" else "ManagedBookmarks";

  name = mkOption {
    type = types.str;
    description = "The name to show.";
  };
  link = types.submodule {
    options = {
      inherit name;
      url = mkOption {
        type = types.str;
        description = "The page to open.";
      };
    };
  };
  folder = types.submodule {
    options = {
      inherit name;
      children = mkOption {
        type = types.listOf bookmark;
        description = "The bookmarks and folders in this folder.";
      };
    };
  };
  # The description of a type that contains itself would not end
  bookmark =
    types.either (types.addCheck link (value: value ? url)) (
      types.addCheck folder (value: value ? children)
    )
    // {
      description = "bookmark or folder";
    };
in
{
  options = {
    bookmarks = mkOption {
      type = types.listOf bookmark;
      default = [ ];
      example = [
        {
          name = "NixOS";
          url = "https://nixos.org";
        }
        {
          name = "Search";
          children = [
            {
              name = "Packages";
              url = "https://search.nixos.org";
            }
          ];
        }
      ];
      description = ''
        Bookmarks in a folder of their own, in the bookmarks bar of every profile. They cannot be
        changed in the browser and are not synced. Your own bookmarks stay as they are.

        To name the folder, add `{ toplevel_name = "Links"; }` to `policies.${policy}`.
      ''
      + lib.optionalString (specs.policies ? Bookmarks) ''

        `policies.Bookmarks` adds them to your own instead. A folder that is no longer in there is
        deleted with everything you put in it.
      '';
    };

    # Inside the type, where `policies = lib.mkDefault { … }` does not lose to it
    policies = mkOption {
      type = types.submodule {
        config.${policy} = lib.mkIf (config.bookmarks != [ ]) config.bookmarks;
      };
    };
  };
}
