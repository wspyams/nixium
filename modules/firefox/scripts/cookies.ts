import { type Note, changeCookie, isCookieValue } from "./cookie";
import { fileOf, readData, writeData } from "./files";
import { isEmpty, isEqual, own, secretIn } from "./merge";

export type Cookies = Record<
  string,
  {
    name: string;
    value: string | { _secret: string };
    host: string;
    path: string;
    port: number;
    isHTTPS: boolean;
    secure: boolean;
    httpOnly: boolean;
    sameSite: "lax" | "none" | "strict";
    expires: number | null;
  }
>;
type Cookie = Cookies[string];
type Known = Note & Pick<Cookie, "name" | "host" | "path">;

const DAY = 24 * 60 * 60 * 1000;

const hash = (text: string) => {
  const hasher = Cc["@mozilla.org/security/hash;1"].createInstance(Ci.nsICryptoHash);
  hasher.init(Ci.nsICryptoHash.SHA256);
  const bytes = Array.from(text, (unit) => unit.charCodeAt(0));
  hasher.update(bytes, bytes.length);
  return hasher.finish(true);
};

const valueOf = ({ value }: Cookie) => {
  if (typeof value === "string") return value;
  try {
    const file = Cc["@mozilla.org/file/local;1"].createInstance(Ci.nsIFile);
    file.initWithPath(value._secret);
    // Reading a pipe would not end
    const text = file.isFile() && secretIn(Cu.readUTF8File(file));
    if (text && isCookieValue(text)) return text;
  } catch {
  }
  Cu.reportError(`nixium: no value of a cookie in ${value._secret}`);
};

const find = ({ name, host, path }: Pick<Cookie, "name" | "host" | "path">) =>
  Services.cookies
    .getCookiesFromHost(host, {})
    .find(
      (cookie) =>
        cookie.host === host &&
        cookie.name === name &&
        cookie.path === path &&
        (cookie.isSession || cookie.expiry > Date.now()),
    );

const set = (cookie: Cookie, value: string) => {
  const { SAMESITE_LAX, SAMESITE_NONE, SAMESITE_STRICT, SCHEME_HTTP, SCHEME_HTTPS } = Ci.nsICookie;
  // More than 400 days are refused
  const end = Math.min((cookie.expires ?? Infinity) * 1000, Date.now() + 400 * DAY);
  const { result, errorString } = Services.cookies.add(
    cookie.host,
    cookie.path,
    cookie.name,
    value,
    cookie.secure,
    cookie.httpOnly,
    false,
    end,
    {},
    { lax: SAMESITE_LAX, none: SAMESITE_NONE, strict: SAMESITE_STRICT }[cookie.sameSite],
    cookie.isHTTPS ? SCHEME_HTTPS : SCHEME_HTTP,
    false,
  );
  if (result !== Ci.nsICookieValidation.eOK) throw new Error(errorString);
};

export const applyCookies = (all: Cookies, report: (...parts: unknown[]) => void) => {
  const file = fileOf("nixium-cookies.json");
  const old = readData(file);
  const known = (old.cookies ?? {}) as Record<string, Known[]>;
  if (isEmpty(all) && isEmpty(known)) return;

  const salt = own(old.hash ?? {}, "salt") ?? Services.uuid.generateUUID().toString();
  const notes: Record<string, Known[]> = {};
  const changes: [key: string, change: () => void][] = [];
  for (const key of Object.keys({ ...known, ...all })) {
    const before = own(known, key) ?? [];
    try {
      const found = own(all, key);
      let wanted: Known | undefined;
      let put = () => {};
      if (found && (found.expires ?? Infinity) * 1000 > Date.now()) {
        const value = valueOf(found);
        if (value === undefined) {
          notes[key] = before;
          continue;
        }
        wanted = { ...found, value: hash(salt + value) };
        put = () => set(found, value);
      }
      const place = found ?? before[0];
      const stored = find(place)?.value;
      const result = changeCookie(
        stored === undefined ? undefined : hash(salt + stored),
        before,
        wanted,
      );
      notes[key] = result.notes as Known[];
      if (result.change === "set") changes.push([key, put]);
      if (result.change === "remove")
        changes.push([
          key,
          () => Services.cookies.remove(place.host, place.name, place.path, {}),
        ]);
    } catch (error) {
      notes[key] = before;
      report(key, error);
    }
  }
  const cookies = Object.fromEntries(Object.entries(notes).filter(([, sets]) => sets.length > 0));
  const state = { hash: { salt }, cookies };
  if (!isEqual(state, old)) writeData(file, state);
  for (const [key, change] of changes)
    try {
      change();
    } catch (error) {
      report(key, error);
    }
};
