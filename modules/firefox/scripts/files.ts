import { type Values, isObject } from "./merge";

export const fileOf = (...names: string[]) => {
  const file = Services.dirsvc.get("ProfD", Ci.nsIFile);
  for (const name of names) file.append(name);
  return file;
};

export const read = (file: nsIFile): Record<string, Values> => {
  if (!file.exists()) return {};
  try {
    const data: Record<string, Values> = JSON.parse(Cu.readUTF8File(file));
    if (Object.values(data).every(isObject)) return data;
  } catch {
  }
  file.clone().moveTo(null, `${file.leafName}.corrupt`);
  return {};
};

export const write = (file: nsIFile, data: Values) => {
  const stream = Cc["@mozilla.org/network/safe-file-output-stream;1"].createInstance(
    Ci.nsIFileOutputStream,
  );
  const [writable, create, truncate] = [0x02, 0x08, 0x20] as const;
  stream.init(file, writable | create | truncate, 0o600, 0);
  // The stream takes bytes
  const text = JSON.stringify(data).replace(
    /[^\0-\x7f]/g,
    (unit) => `\\u${unit.charCodeAt(0).toString(16).padStart(4, "0")}`,
  );
  stream.write(text, text.length);
  stream.QueryInterface(Ci.nsISafeOutputStream).finish();
};
