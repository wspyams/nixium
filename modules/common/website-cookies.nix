{ lib }:
let
  inherit (lib) mkOption types;
  inherit (import ./values.nix { inherit lib; }) secret;
  origin = import ./origin.nix { inherit lib; };

  # What both browsers take: ASCII without control characters, and no space at an end
  text = "([!-:<-~]([ -:<-~]*[!-:<-~])?)?";
in
{
  typeFor =
    isSecure:
    types.submodule {
      options = {
        value = mkOption {
          type = types.either (types.strMatching text) secret;
          example = {
            _secret = "/run/agenix/token";
          };
          description = ''
            The value, or for a login `{ _secret = "/run/agenix/token"; }`, the path of a file that you
            can read. Every user of the machine can read a value that is written here. The file is read at
            every start, without the newline at its end. While it is missing, empty or not a value of a
            cookie, nothing changes.
          '';
        };
        domain = mkOption {
          type = types.nullOr (types.strMatching "[a-z0-9_-]+(\\.[a-z0-9_-]+)+");
          default = null;
          example = "example.org";
          description = "This domain and all its subdomains get the cookie, instead of only the website.";
        };
        path = mkOption {
          type = types.strMatching "/[!-:<-~]*";
          default = "/";
          description = "Only pages below this path get the cookie.";
        };
        secure = mkOption {
          type = types.bool;
          default = isSecure;
          defaultText = lib.literalMD "whether the website has HTTPS";
          description = "Whether the cookie is only sent with HTTPS.";
        };
        httpOnly = mkOption {
          type = types.bool;
          default = false;
          description = "Whether scripts of the website cannot read the cookie.";
        };
        sameSite = mkOption {
          type = types.enum [
            "lax"
            "none"
            "strict"
          ];
          default = "lax";
          description = ''
            Whether other websites can send the cookie: `none` always, which needs `secure`, `lax` with links
            to the website, and `strict` never.
          '';
        };
        expires = mkOption {
          type = types.nullOr types.ints.unsigned;
          default = null;
          example = 1893456000;
          description = ''
            When the cookie ends, in seconds since 1970, as `date +%s` prints them. After that it counts as
            not declared. By default, and at most, it lasts for 400 days, and is then set again.
          '';
        };
      };
    };

  # By what makes two of them the same cookie. A name has no `;`, and a host no `/`
  toStored =
    website: cookies:
    let
      inherit (origin.parse website)
        scheme
        host
        port
        isAddress
        ;
      check =
        name: isWrong: message:
        lib.throwIf isWrong "websites.\"${website}\".cookies.\"${name}\": ${message}";
    in
    lib.mapAttrs' (
      name: cookie:
      let
        inherit (cookie) domain path;
        stored = if domain == null then host else ".${domain}";
      in
      check name (lib.match "[A-Za-z0-9!#$%&'*+.^_`|~-]+" name == null) "this is not a name of a cookie."
        check
        name
        (domain != null && (isAddress || !lib.hasSuffix ".${domain}" ".${host}"))
        "the website is not in the domain `${toString domain}`."
        check
        name
        (cookie.sameSite == "none" && !cookie.secure)
        "`sameSite = \"none\"` needs `secure`."
        lib.nameValuePair
        "${name};${stored}${path}"
        (
          removeAttrs cookie [ "domain" ]
          // {
            inherit name port;
            host = stored;
            isHTTPS = scheme == "https";
          }
        )
    ) cookies;
}
