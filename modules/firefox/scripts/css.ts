import { type Declared, settingsOfProfile } from "./profile";

declare const declared: Declared<{ interface?: string; websites?: string }>;

const styles = settingsOfProfile(declared.profiles) ?? declared.shared;

const isLink = (file: nsIFile) => {
  try {
    return file.isSymlink();
  } catch {
    return false; // It does not exist
  }
};
const write = (file: nsIFile, text: string) => {
  const stream = Cc["@mozilla.org/network/file-output-stream;1"].createInstance(
    Ci.nsIFileOutputStream,
  );
  stream.init(file, -1, 0o600, 0);
  stream.write(text, text.length);
  stream.close();
};
const fileOf = (name: string) => {
  const file = Services.dirsvc.get("ProfD", Ci.nsIFile);
  file.append("chrome");
  file.append(name);
  return file;
};
const apply = (name: string, path?: string) => {
  const file = fileOf(name);
  // The browser reads this one before a change here could reach it, so it is always the same
  const ours = `/* nixium */ @import "nixium-${name}";\n`;
  const exists = isLink(file) || file.exists();
  // Reading a pipe would not end, here and in the browser
  if (file.exists() && file.isSpecial())
    defaultPref("toolkit.legacyUserProfileCustomizations.stylesheets", false);
  if (exists && (isLink(file) || !file.isFile() || Cu.readUTF8File(file) !== ours)) {
    if (path) Cu.reportError(`nixium: this profile has its own ${name}`);
    return;
  }
  const style = fileOf(`nixium-${name}`);
  if (isLink(style) || style.exists()) style.remove(false);
  if (!path) {
    if (exists) file.remove(false);
    return;
  }
  if (!file.parent.exists()) file.parent.create(Ci.nsIFile.DIRECTORY_TYPE, 0o700);
  // An import, so that the paths in the style sheet stay relative to where it is
  const source = Cc["@mozilla.org/file/local;1"].createInstance(Ci.nsIFile);
  source.initWithPath(path);
  write(style, `@import "${Services.io.newFileURI(source).spec}";\n`);
  if (!exists) write(file, ours);
};
for (const [name, path] of [
  ["userChrome.css", styles.interface],
  ["userContent.css", styles.websites],
] as const) {
  // An error here would keep the browser from starting
  try {
    apply(name, path);
  } catch (error) {
    Cu.reportError(`nixium: could not write ${name}: ${error}`);
  }
}
