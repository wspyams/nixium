# Features

- [Profiles](#profiles)
- [Bookmarks](#bookmarks)
- [Search engines](#search-engines)
- [Containers](#containers)
- [Style sheets](#style-sheets)

## Profiles

```nix
{
  programs.nixium.helium = {
    enable = true;
    layout = "vertical";
    profileSettings."Profile 1".layout = "compact";
  };
}
```

`chrome://version` shows the directory of a profile. For Firefox, use its name in `about:profiles`. Policies apply to every profile.

## Bookmarks

```nix
{
  programs.nixium.firefox = {
    enable = true;
    bookmarksBar.show = true;
    bookmarks = [
      { name = "NixOS"; url = "https://nixos.org"; }
      {
        name = "Search";
        children = [
          { name = "Packages"; url = "https://search.nixos.org"; }
          { name = "Options"; url = "https://search.nixos.org/options"; }
        ];
      }
    ];
  };
}
```

They are in a folder of their own in the bookmarks bar, next to your own bookmarks.

## Search engines

```nix
{
  programs.nixium.helium = {
    enable = true;
    search = {
      default = "startpage";
      engines = {
        startpage = {
          name = "Startpage";
          url = "https://www.startpage.com/do/search?q={searchTerms}";
        };
        nix = { # type `nix`, a space and what you look for
          name = "NixOS packages";
          url = "https://search.nixos.org/packages?query={searchTerms}";
        };
      };
    };
  };
}
```

Your own engines stay, but Firefox replaces one that has the same name. For Firefox, `default` can also be one that the browser has, such as `"DuckDuckGo"`, and there are `privateDefault` and `hidden`. Edge and Vivaldi do not have these options.

## Containers

For Brave, Helium and browsers based on Firefox.

```nix
{
  programs.nixium.librewolf = {
    enable = true;
    containers = {
      work = { name = "Work"; icon = "briefcase"; color = "orange"; };
      shopping = { name = "Shopping"; icon = "cart"; color = "pink"; };
    };
  };
}
```

You can rename one at any time, because the data belongs to `work` and `shopping`. A container that you remove here stays in the browser with its logins, until you delete it there.

## Style sheets

For browsers based on Firefox.

```nix
{
  programs.nixium.firefox = {
    enable = true;
    css.interface = ./interface.css;
    css.websites = ''
      @-moz-document domain("example.org") {
        body { background: black; }
      }
    '';
    profileSettings.work.css.interface = ./work.css;
  };
}
```

These are what `userChrome.css` and `userContent.css` are for. A profile that has such a file of your own keeps it, without what is set here.
