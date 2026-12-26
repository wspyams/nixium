import { changeSettings } from "./feature";
import { type Values, isEqual, isObject, objectIn, own, pick } from "./merge";
import { type Declared, settingsOfProfile } from "./profile";

declare const declared: Declared<Values> & { defaults: Values };

const { prefs } = Services;
const wanted = settingsOfProfile(declared.profiles) ?? declared.shared;

// What was set last time and what was there before, next to the values, so that they are saved
// together
const [setBranch, backupBranch] = ["nixium.set.", "nixium.backup."];

const textOf = (value: unknown) => (typeof value === "object" ? JSON.stringify(value) : value);
const read = (name: string, kind: string) => {
  if (!prefs.prefHasUserValue(name)) return undefined;
  if (kind === "boolean") return prefs.getBoolPref(name);
  if (kind === "number") return prefs.getIntPref(name);
  return prefs.getStringPref(name);
};
const write = (name: string, value: unknown) => {
  if (typeof value === "boolean") prefs.setBoolPref(name, value);
  else if (typeof value === "number") prefs.setIntPref(name, value);
  else if (typeof value === "string") prefs.setStringPref(name, value);
  else prefs.clearUserPref(name);
};

const parse = (name: string): unknown => {
  const text = prefs.getStringPref(name, "");
  return text ? JSON.parse(text) : undefined;
};

const backUp = (name: string, values: Values) => {
  const backup = parse(backupBranch + name);
  write(backupBranch + name, JSON.stringify({ ...values, ...(isObject(backup) ? backup : {}) }));
};

const apply = (name: string) => {
  const previous = parse(setBranch + name);
  const value = own(wanted, name);

  if (isObject(value ?? previous)) {
    const stored = parse(name);
    const settings = changeSettings(
      stored,
      isObject(previous) ? previous : {},
      isObject(value) ? value : {},
      objectIn(declared.defaults, name),
    );
    if (!isEqual(settings, stored)) {
      if (value !== undefined && isObject(stored) && prefs.prefHasUserValue(name))
        backUp(
          name,
          pick(stored, (key) => !isEqual(stored[key], settings[key])),
        );
      write(name, JSON.stringify(settings));
    }
  } else {
    const before = read(name, typeof textOf(value ?? previous));
    if (value === undefined) {
      if (before === textOf(previous)) write(name, undefined);
    } else {
      if (before !== undefined && before !== textOf(value)) backUp(name, { value: before });
      write(name, textOf(value));
    }
  }
  write(setBranch + name, value === undefined ? undefined : JSON.stringify(value));
};

const names = prefs.getChildList(setBranch).map((name) => name.slice(setBranch.length));
for (const name of new Set([...names, ...Object.keys(wanted)]))
  try {
    apply(name);
  } catch (error) {
    Cu.reportError(`nixium: could not change ${name}: ${error}`);
  }
