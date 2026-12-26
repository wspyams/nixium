import { type Values, isEqual, isObject, own } from "./merge";

export type Shortcut = { key: string | null; modifiers: string[] };
type Keys = { modifiers?: string; key?: string; keycode?: string };
// Without a key, the shortcut is off. `null` is for what the browser has by itself
type Stored = (Keys & { "zen-website-conflict"?: string }) | null;
// What is set from here, and what was there before. A kill can leave more than one that was set
type Known = { set: Keys[]; before: Stored };

const names = ["modifiers", "key", "keycode"] as const;

export const keysOf = ({ key, modifiers }: Shortcut): Keys => {
  if (key === null) return {};
  const held = modifiers.map((name) => (name === "ctrl" ? "accel" : name)).sort();
  return {
    ...(held.length > 0 && { modifiers: [...new Set(held)].join(",") }),
    ...(key.startsWith("VK_") ? { keycode: key } : { key: key.toUpperCase() }),
  };
};
const isSame = (stored: Stored, keys: Stored) =>
  stored && keys ? names.every((name) => stored[name] === keys[name]) : stored === keys;

export const applyShortcuts = async (window: ZenWindow, shortcuts: Record<string, Shortcut>) => {
  Cu.importGlobalProperties(["IOUtils", "PathUtils"]);
  const { CustomKeys } = ChromeUtils.importESModule(
    "moz-src:///browser/components/customkeys/CustomKeys.sys.mjs",
  );
  const path = PathUtils.join(PathUtils.profileDir, "customKeys.json");
  const file = (await IOUtils.exists(path)) ? await IOUtils.readJSON(path) : {};
  if (!isObject(file)) throw new Error("customKeys.json has an unknown format");

  const storedOf = (id: string): Stored => {
    // The file does not have changes of this start
    const element = window.document.getElementById(id);
    const isChanged = element && CustomKeys.getDefaultKey(id);
    const read = isChanged
      ? (name: string) => element.getAttribute(name)
      : (name: string) => own((own(file, id) ?? {}) as Values, name);
    if (!isChanged && !own(file, id)) return null;
    return Object.fromEntries(
      [...names, "zen-website-conflict"].flatMap((name) => (read(name) ? [[name, read(name)]] : [])),
    );
  };

  const preference = "nixium.keyboardShortcuts";
  const load = (): Record<string, Known> => {
    try {
      return JSON.parse(Services.prefs.getStringPref(preference, "{}"));
    } catch {
      return {};
    }
  };
  const known = load();
  const changes: [id: string, stored: Stored][] = [];
  for (const id of Object.keys({ ...known, ...shortcuts })) {
    const now = storedOf(id);
    const was = own(known, id);
    const isOurs = was?.set.some((keys) => isSame(now, keys)) ?? false;
    const shortcut = own(shortcuts, id);
    if (!shortcut) {
      if (was && isOurs && !isEqual(now, was.before)) changes.push([id, was.before]);
      else delete known[id];
      continue;
    }

    const keys = keysOf(shortcut);
    const isMissing =
      window.document.getElementById(id)?.tagName !== "key" ||
      (keys.keycode && !Object.hasOwn(window.KeyEvent, `DOM_${keys.keycode}`));
    if (isMissing) {
      Cu.reportError(`nixium: Zen has no shortcut ${id}, or no key ${shortcut.key}`);
      continue;
    }
    const isDone = isSame(now, keys);
    const others = isDone ? [] : (was?.set ?? []).filter((other) => !isSame(other, keys));
    known[id] = { set: [...others, keys], before: was && isOurs ? was.before : now };
    if (!isDone)
      changes.push([id, { ...keys, "zen-website-conflict": now?.["zen-website-conflict"] }]);
  }

  // Before the changes, because Zen saves those later
  Services.prefs.setStringPref(preference, JSON.stringify(known));
  Services.prefs.savePrefFile(null);
  for (const [id, stored] of changes) {
    // Zen would drop keys that are the same as its own
    CustomKeys.resetKey(id);
    if (stored) CustomKeys.changeKey(id, stored);
  }
};
