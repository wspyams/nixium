# Websites

- [Which websites may keep cookies](#which-websites-may-keep-cookies)
- [Cookies and IndexedDB](#cookies-and-indexeddb)
- [Local storage in Chromium (alpha)](#local-storage-in-chromium-alpha)

> [!WARNING]
> Every user of the machine can read what you set here, so never put passwords or tokens here. Only a cookie can take one from a file.

## Which websites may keep cookies

```nix
{
  programs.nixium.firefox = {
    enable = true;
    thirdPartyCookies = "block";
    cookies = {
      default = "session-only";
      allow = [ "https://github.com" ]; # with its subdomains
      block = [ "https://example.org" ];
    };
  };
}
```

`default` can also be `"allow"` or `"block"`, and `sessionOnly` is a list like the other two.

## Cookies and IndexedDB

```nix
{
  programs.nixium.firefox = {
    enable = true;
    websites."https://example.org" = {
      cookies = {
        language.value = "en";
        session = {
          value._secret = "/run/agenix/session";
          httpOnly = true;
        };
      };
      indexedDB.settings.options.theme.dark = true; # by database, store and key
    };
  };
}
```

A new value that the website gives a cookie stays, until you change the declaration or the file. A cookie or record that the website had before is never changed. The website has to have made the database and the store before.

To see the names and values, open the website, press F12 and look at Storage, or at Application in browsers based on Chromium.

## Local storage in Chromium (alpha)

```nix
{
  programs.nixium.chromium = {
    enable = true;
    websites."https://www.twitch.tv".localStorage.bttv_settings = {
      splitChat = true;
      clickToPlay = true;
    };
  };
}
```

For browsers based on Chromium, all data of websites needs the [unsafe modules](extensions.md#indexeddb-alpha). In those based on Firefox, it works with the normal ones. Edge does not take cookies from here.

> [!WARNING]
> Back up the profile first: with Chromium, a mistake here can log you out of every website.

What is replaced in the local storage for the first time stays in `nixium-backup`, in the directory of the browser, or in the profile for Firefox.
