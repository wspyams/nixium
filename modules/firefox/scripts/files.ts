import { type Values, isObject } from "./merge";

export const fileOf = (...names: string[]) => {
  const file = Services.dirsvc.get("ProfD", Ci.nsIFile);
  for (const name of names) file.append(name);
  return file;
};

export const fileAt = (path: string, ...names: string[]) => {
  const file = Cc["@mozilla.org/file/local;1"].createInstance(Ci.nsIFile);
  file.initWithPath(path);
  for (const name of names) file.append(name);
  return file;
};

export const isLink = (file: nsIFile) => {
  try {
    return file.isSymlink();
  } catch {
    return false; // It does not exist
  }
};

export const readData = (file: nsIFile): Record<string, Values> => {
  if (!file.exists()) return {};
  try {
    const data: Record<string, Values> = JSON.parse(Cu.readUTF8File(file));
    if (Object.values(data).every(isObject)) return data;
  } catch {
  }
  file.clone().moveTo(null, `${file.leafName}.corrupt`);
  return {};
};
export const writeData = (file: nsIFile, data: Values) => write(file, JSON.stringify(data));

export const write = (file: nsIFile, text: string) => {
  Cu.importGlobalProperties(["TextEncoder"]);
  // The stream takes bytes
  const bytes = Array.from(new TextEncoder().encode(text), (byte) => String.fromCharCode(byte)).join(
    "",
  );
  if (!file.parent.exists()) file.parent.create(Ci.nsIFile.DIRECTORY_TYPE, 0o700);
  const stream = Cc["@mozilla.org/network/safe-file-output-stream;1"].createInstance(
    Ci.nsIFileOutputStream,
  );
  const [writable, create, truncate] = [0x02, 0x08, 0x20] as const;
  stream.init(file, writable | create | truncate, 0o600, 0);
  stream.write(bytes, bytes.length);
  stream.QueryInterface(Ci.nsISafeOutputStream).finish();
};
