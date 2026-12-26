import {
  type Change,
  type Values,
  changesOf,
  isEmpty,
  isEqual,
  isJSON,
  isObject,
  newSecrets,
  objectIn,
  own,
  pick,
  secretIn,
  setIn,
  toBackUp,
  withSecrets,
} from "./merge";
import { type Declared, onProfile, settingsOfProfile } from "./profile";

declare const declared: Declared<Record<string, Record<string, Values>>>;

type Area = {
  get: (keys: string[]) => Promise<Values>;
  change: (keys: string[], changesOf: (before: Values) => Change[]) => Promise<void>;
};

onProfile(() => {
  Cu.importGlobalProperties(["IOUtils", "PathUtils"]);
  const load = <Name extends keyof Modules>(module: Name) =>
    ChromeUtils.importESModule(`resource://gre/modules/${module}.sys.mjs`);
  const { ExtensionParent } = load("ExtensionParent");
  const { ExtensionStorageIDB } = load("ExtensionStorageIDB");
  const { extensionStorageSync } = load("ExtensionStorageSync");

  const storage = settingsOfProfile(declared.profiles) ?? declared.shared;

  const read = async (path: string): Promise<Values> => {
    if (!(await IOUtils.exists(path))) return {};
    const data = await IOUtils.readJSON(path).catch(() => null);
    if (isObject(data)) return data;
    await IOUtils.move(path, `${path}.corrupt`);
    return {};
  };
  const write = (path: string, data: Values) =>
    IOUtils.writeJSON(path, data, { tmpPath: `${path}.new`, flush: true });

  // What was declared last time. A change writes it before and after, so that a kill in between
  // leaves both the old and the new values known
  const statePath = PathUtils.join(PathUtils.profileDir, "nixium-storage.json");
  const loaded = read(statePath);
  let saved: Promise<unknown> = Promise.resolve();
  const save = (state: Values, id: string, name: string, sets: Values[]) => {
    if (isEqual(own(objectIn(state, id), name), sets)) return saved;
    state[id] = { ...objectIn(state, id), [name]: sets };
    const saving = saved.then(() => write(statePath, state));
    saved = saving.catch(() => {});
    return saving;
  };

  const areas: Record<string, (extension: Extension) => Area | Promise<Area>> = {
    local: async (extension) => {
      // This also moves data from the file that older versions of the browser used
      const { backendEnabled } = await ExtensionStorageIDB.selectBackend({ extension });
      if (!backendEnabled) throw new Error("the database is not in use");
      const database = await ExtensionStorageIDB.open(
        ExtensionStorageIDB.getStoragePrincipal(extension),
        extension.hasPermission("unlimitedStorage"),
      );
      return {
        get: (keys) => database.get(keys),
        // In one transaction, because a page of the extension can write at any time
        change: async (keys, changesOf) => {
          const [name] = database.objectStoreNames;
          const transaction = database.transaction(name, "readwrite");
          const completed = transaction.promiseComplete();
          const changes: Record<string, { oldValue: unknown; newValue: unknown }> = {};
          try {
            const store = transaction.objectStore(name);
            const values: Change[] = [];
            for (const key of keys) values.push([key, await store.get(key)]);
            const before = Object.fromEntries(values);
            for (const [key, newValue] of changesOf(before)) {
              if (newValue === undefined) await store.delete(key);
              else await store.put(newValue, key);
              changes[key] = { oldValue: before[key], newValue };
            }
          } catch (error) {
            completed.catch(() => {});
            transaction.abort();
            throw error;
          }
          await completed;
          if (!isEmpty(changes)) ExtensionStorageIDB.notifyListeners(extension.id, changes);
        },
      };
    },
    sync: (extension) => ({
      get: (keys) => extensionStorageSync.get(extension, keys),
      change: async (keys, changesOf) => {
        const changes = changesOf(await extensionStorageSync.get(extension, keys));
        const changed = changes.filter(([, value]) => value !== undefined);
        const removed = changes.filter(([, value]) => value === undefined);
        if (changed.length > 0)
          await extensionStorageSync.set(extension, Object.fromEntries(changed));
        if (removed.length > 0)
          await extensionStorageSync.remove(
            extension,
            removed.map(([key]) => key),
          );
      },
    }),
  };

  const readSecret = async (path: string) => {
    try {
      // Reading a pipe would not end
      const { type } = await IOUtils.stat(path);
      const text = type === "regular" && secretIn(await IOUtils.readUTF8(path));
      if (text) return text;
    } catch {}
    Cu.reportError(`nixium: no text in ${path}`);
  };

  const backUp = async (path: string, values: Change[]) => {
    const backup = await read(path);
    const added = values.filter(([key, value]) => !Object.hasOwn(backup, key) && isJSON(value));
    if (added.length === 0) return backup;
    const all = { ...backup, ...Object.fromEntries(added) };
    await IOUtils.makeDirectory(PathUtils.parent(path), { permissions: 0o700 });
    await write(path, all);
    return all;
  };

  const apply = async (extension: Extension, name: string) => {
    const state = await loaded;
    const { id } = extension;
    const previous = [own(objectIn(state, id), name) ?? []].flat().filter(isObject);
    const wanted = own(own(storage, id) ?? {}, name) ?? {};
    const keys = Object.keys(Object.assign({}, ...previous, wanted));
    if (keys.length === 0) return;

    const area = await areas[name](extension);
    const values = await withSecrets(wanted, readSecret);
    const find = (before: Values) => changesOf(before, previous, wanted, values, name);
    const before = await area.get(keys);
    let set = setIn(before, previous, wanted, values);
    const isKnown = previous.some((other) => isEqual(other, set));
    const found = find(before);
    const backup = await backUp(
      PathUtils.join(PathUtils.profileDir, "nixium-backup", `${id}.${name}.json`),
      Object.entries(toBackUp(before, previous, [...found.map(([key]) => key), ...newSecrets(set, previous)])),
    );
    const kept = new Set<string>();
    if (found.length > 0) {
      await save(state, id, name, isKnown ? previous : [...previous, set]);
      // The extension can have changed something since then
      await area.change(keys, (before) => {
        set = setIn(before, previous, wanted, values);
        return find(before).filter(([key]) => {
          const isSafe =
            own(toBackUp(before, previous, [key]), key) === undefined || Object.hasOwn(backup, key);
          if (!isSafe) kept.add(key);
          return isSafe;
        });
      });
    }

    const sets = [
      ...previous.map((set) => pick(set, (key) => kept.has(key))),
      pick(set, (key) => !kept.has(key)),
    ];
    await save(
      state,
      id,
      name,
      sets.filter((set) => !isEmpty(set)),
    );
    if (kept.size > 0) throw new Error(`${name}: no backup of ${[...kept].join(", ")}`);
  };

  // An update can start the extension again before this is done
  const running = new Map<string, Promise<void>>();
  const applyAll = (extension: Extension) => {
    const applied = Promise.resolve(running.get(extension.id)).then(() => applyAreas(extension));
    running.set(extension.id, applied);
    return applied;
  };
  const applyAreas = async (extension: Extension) => {
    const results = await Promise.allSettled(
      Object.keys(areas).map((name) => apply(extension, name)),
    );
    for (const result of results)
      if (result.status === "rejected")
        Cu.reportError(`nixium: could not change the storage of ${extension.id}: ${result.reason}`);
  };

  ExtensionParent.apiManager.on("startup", (_, extension) => {
    if (!extension.hasPermission("storage")) return;

    // The background scripts wait, because they read the storage when they start
    const { emit, runManifest } = extension;
    if (extension.startupReason !== "APP_STARTUP") {
      const applied = applyAll(extension);
      extension.runManifest = async (manifest) => {
        await applied;
        if (!extension.hasShutdown) await runManifest.call(extension, manifest);
      };
    } else if (!extension.updateReason) {
      // The rest does not wait, so that an ad blocker does not miss the first requests. After an
      // update nothing could wait alone, so the values follow at the next start
      const applied = applyAll(extension);
      extension.emit = (event, ...values) => {
        const send = () => emit.call(extension, event, ...values);
        return event === "start-background-script" ? applied.then(send) : send();
      };
    }
  });
});
