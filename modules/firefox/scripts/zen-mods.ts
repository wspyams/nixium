import { fileAt, fileOf, isLink, write } from "./files";
import { type Values, isEqual, isObject, own } from "./merge";

export type Mod = { name: string; src: string };

// Not the ID that a mod has in the store, which Zen would update
const prefix = "nixium-";

const read = (file: nsIFile): unknown => JSON.parse(Cu.readUTF8File(file));

const copy = (source: nsIFile, target: nsIFile) => {
  if (source.exists()) write(target, Cu.readUTF8File(source));
  else if (target.exists()) target.remove(false);
};

// Zen writes these to the profile where they are missing
const setDefaults = (preferences: unknown) => {
  if (!Array.isArray(preferences)) throw new Error("preferences.json is not a list");
  for (const { type, property, defaultValue, disabledOn } of preferences) {
    if (defaultValue === undefined || disabledOn?.includes("linux")) continue;
    if (Services.prefs.getPrefType(property) !== Services.prefs.PREF_INVALID) continue;
    // Zen takes every text for on, also "false"
    defaultPref(property, type === "checkbox" ? Boolean(defaultValue) : `${defaultValue}`);
  }
};

export const applyMods = (mods: Record<string, Mod>) => {
  const listFile = fileOf("zen-themes.json");
  const styleFile = fileOf("chrome", "zen-themes.css");
  const folderOf = (id: string) => fileOf("chrome", "zen-themes", id);
  if (isLink(listFile) || isLink(styleFile)) throw new Error("the files of Zen are links");

  const list = listFile.exists() ? read(listFile) : {};
  if (!isObject(list) || !Object.values(list).every(isObject))
    throw new Error("zen-themes.json has an unknown format");

  const wanted: Record<string, Values> = {};
  for (const [key, { name, src }] of Object.entries(mods)) {
    const id = prefix + encodeURIComponent(key);
    const preferences = fileAt(src, "preferences.json");
    const hasPreferences = preferences.exists();
    try {
      if (!fileAt(src, "chrome.css").exists()) throw new Error("it has no chrome.css");
      if (hasPreferences) setDefaults(read(preferences));
    } catch (error) {
      Cu.reportError(`nixium: could not read the mod ${key}: ${error}`);
      if (own(list, id)) wanted[id] = list[id] as Values;
      continue;
    }
    wanted[id] = {
      id,
      name,
      description: "",
      author: "nixium",
      version: "1.0.0",
      enabled: true,
      preferences: hasPreferences,
      source: src,
    };
  }

  const isStale = (id: string) => id.startsWith(prefix) && !Object.hasOwn(wanted, id);
  const changed = Object.keys(wanted).filter(
    (id) => !isEqual(own(list, id), wanted[id]) || !folderOf(id).exists(),
  );
  const stale = Object.keys(list).filter(isStale);
  if (changed.length === 0 && stale.length === 0) return;

  for (const id of changed)
    for (const name of ["chrome.css", "preferences.json"]) {
      const target = folderOf(id);
      target.append(name);
      copy(fileAt(`${wanted[id].source}`, name), target);
    }

  const after = Object.fromEntries(
    Object.entries({ ...list, ...wanted }).filter(([id]) => !isStale(id)),
  ) as Record<string, Values>;
  // Zen only reads this file when it starts, and writes it when a mod changes in the settings
  if (!Services.prefs.getBoolPref("zen.themes.disable-all", false)) {
    const styles = Object.entries(after)
      .filter(([, mod]) => mod.enabled !== false)
      .map(([id]) => fileOf("chrome", "zen-themes", id, "chrome.css"))
      .filter((file) => file.exists())
      .map((file) => Cu.readUTF8File(file));
    write(styleFile, styles.join("\n"));
  }
  // Last, because a start in between has to do all of this again
  write(listFile, JSON.stringify(after));
  for (const id of stale) if (folderOf(id).exists()) folderOf(id).remove(true);
};
