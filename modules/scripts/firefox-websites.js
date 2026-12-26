// `declared`, `firefox-merge.js` and `firefox-website.js` come before this file. All of this happens
// before the browser goes on, and so before the first page of a website.
const start = () => {
  const { currentProfile } = Cc["@mozilla.org/toolkit/profile-service;1"].getService(
    Ci.nsIToolkitProfileService,
  );
  const websites = own(declared.profiles, currentProfile?.name) ?? declared.shared;

  const fileOf = (...names) => {
    const file = Services.dirsvc.get("ProfD", Ci.nsIFile);
    for (const name of names) file.append(name);
    return file;
  };
  const read = (file) => {
    if (!file.exists()) return {};
    try {
      const data = JSON.parse(Cu.readUTF8File(file));
      if (Object.values(data).every((keys) => kindOf(keys) === "object")) return data;
    } catch {
      // It is damaged.
    }
    file.clone().moveTo(null, `${file.leafName}.corrupt`);
    return {};
  };
  // Complete and on the disk, or not at all. Only the user can read it.
  const write = (file, data) => {
    const stream = Cc["@mozilla.org/network/safe-file-output-stream;1"].createInstance(
      Ci.nsIFileOutputStream,
    );
    const [writable, create, truncate] = [0x02, 0x08, 0x20];
    stream.init(file, writable | create | truncate, 0o600, 0);
    // The stream takes bytes.
    const text = JSON.stringify(data).replace(
      /[^\0-\x7f]/g,
      (unit) => `\\u${unit.charCodeAt(0).toString(16).padStart(4, "0")}`,
    );
    stream.write(text, text.length);
    stream.QueryInterface(Ci.nsISafeOutputStream).finish();
  };

  // `values` has what is from here, by origin and key. The browser writes the data to the disk only
  // some seconds later, so the values from before stay in the list until a start finds the new one.
  // `checked` has the websites where nothing had to change, with their file at that time.
  const stateFile = fileOf("nixium-websites.json");
  const backupFile = fileOf("nixium-backup", "websites.json");

  // Opening the data of a website takes the browser about 60 ms.
  const checkOf = (origin) => {
    const directory = origin.replace(/[:/]/g, "+");
    const file = fileOf("storage", "default", directory, "ls", "data.sqlite");
    if (!file.exists()) return undefined;
    return {
      declared: own(websites, origin) ?? {},
      file: `${file.fileSize} ${file.lastModifiedTime}`,
    };
  };

  // One empty document after another, each of a website, gives their storage without a request.
  let browser;
  const storageOf = (origin) => {
    const principal = Services.scriptSecurityManager.createContentPrincipalFromOrigin(origin);
    browser ??= Services.appShell.createWindowlessBrowser(false);
    browser.docShell.createAboutBlankDocumentViewer(principal, principal);
    return browser.docShell.domWindow.localStorage;
  };

  const changeWebsite = (origin, storage, state, backup) => {
    const previous = own(state.values, origin) ?? {};
    const wanted = own(websites, origin) ?? {};
    const check = checkOf(origin);
    const notes = {};
    const changes = [];
    let isDone = true;
    for (const key of Object.keys({ ...previous, ...wanted })) {
      const known = own(previous, key) ?? [];
      const stored = storage.getItem(key);
      try {
        const { text, note } = changeText(stored, known, own(wanted, key));
        const isChanged = text !== stored;
        const sets = [...(isChanged ? known : []), ...(note === undefined ? [] : [note])];
        if (sets.length > 0) notes[key] = sets;
        if (!isChanged) continue;
        changes.push([key, text]);
        const isOurs = stored === null || known.some((was) => stored === textOf(was));
        if (!isOurs && own(own(backup, origin) ?? {}, key) === undefined)
          backup[origin] = { ...own(backup, origin), [key]: stored };
      } catch (error) {
        isDone = false;
        notes[key] = known;
        report(origin, key, error);
      }
    }
    delete state.values[origin];
    delete state.checked[origin];
    if (!isEmpty(notes)) state.values[origin] = notes;
    if (!isEmpty(notes) && isDone && changes.length === 0 && check) state.checked[origin] = check;
    return changes;
  };

  const apply = () => {
    const [oldState, oldBackup] = [read(stateFile), read(backupFile)];
    const state = { values: { ...oldState.values }, checked: { ...oldState.checked } };
    const backup = { ...oldBackup };
    const changes = [];
    try {
      for (const origin of Object.keys({ ...state.values, ...websites }))
        try {
          const check = checkOf(origin);
          if (check && isEqual(own(state.checked, origin), check)) continue;
          const storage = storageOf(origin);
          for (const [key, text] of changeWebsite(origin, storage, state, backup))
            changes.push({ origin, storage, key, text });
        } catch (error) {
          report(origin, error);
        }

      if (!isEqual(backup, oldBackup)) {
        const directory = backupFile.parent;
        if (!directory.exists()) directory.create(Ci.nsIFile.DIRECTORY_TYPE, 0o700);
        write(backupFile, backup);
      }
      if (!isEqual(state, oldState)) write(stateFile, state);
      for (const { origin, storage, key, text } of changes)
        try {
          if (text === null) storage.removeItem(key);
          else storage.setItem(key, text);
        } catch (error) {
          report(origin, key, error);
        }
    } catch (error) {
      report(error);
    } finally {
      browser?.close();
      browser = undefined;
    }
  };
  apply();

  // After a crash, a browser that clears the data of websites when it exits does that now.
  let pending = JSON.parse(Services.prefs.getStringPref("privacy.sanitize.pending", "[]")).filter(
    ({ id }) => id !== "newtab-container",
  ).length;
  if (pending === 0) return;
  const topic = "sanitizer-sanitization-complete";
  const again = () => {
    pending -= 1;
    if (pending === 0) Services.obs.removeObserver(again, topic);
    apply();
  };
  Services.obs.addObserver(again, topic);
};
const report = (...parts) =>
  Cu.reportError(`nixium: could not change the data of websites: ${parts.join(": ")}`);

const topic = "profile-after-change";
const observer = () => {
  Services.obs.removeObserver(observer, topic);
  start();
};
Services.obs.addObserver(observer, topic);
