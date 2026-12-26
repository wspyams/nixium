import { fileOf, readData, writeData } from "./files";
import { type Values, isEmpty, isEqual, isObject, objectIn, own } from "./merge";
import { changeRecord, keyOf } from "./record";

type Databases<Value> = Record<string, Record<string, Record<string, Value>>>;
export type IndexedDB = Record<string, Databases<unknown>>;
type Report = (...parts: unknown[]) => void;

const settled = <T>(request: IDBRequest<T>) =>
  new Promise<T>((resolve, reject) => {
    request.onsuccess = () => resolve(request.result);
    request.onerror = (event) => {
      // One that is refused does not revert the others
      event.preventDefault();
      reject(request.error);
    };
  });

const directoryOf = (origin: string) =>
  fileOf("storage", "default", origin.replace(/[:/]/g, "+"), "idb");

// Nothing for a database that the website has not made, because it could not set that up later
const open = async (origin: string, name: string) => {
  if (!directoryOf(origin).exists()) return undefined;
  const principal = Services.scriptSecurityManager.createContentPrincipalFromOrigin(origin);
  const request = indexedDB.openForPrincipal(principal, name);
  let isMissing = false;
  request.onupgradeneeded = () => {
    isMissing = true;
    request.transaction?.abort();
  };
  try {
    return await settled(request);
  } catch (error) {
    if (isMissing) return undefined;
    throw error;
  }
};

const changeStore = async (
  store: IDBObjectStore,
  known: Record<string, unknown[]>,
  declared: Values,
  report: Report,
) => {
  const { keyPath } = store;
  // Numbers come before dates, and those before texts
  const first = (await settled(store.openKeyCursor()))?.key;
  const last = (await settled(store.openKeyCursor(null, "prev")))?.key;
  const hasOnlyNumbers = store.autoIncrement || typeof last === "number";
  const hasOnlyTexts = typeof first === "string" && typeof last === "string";

  const notes: Record<string, unknown[]> = {};
  const changes: [name: string, change: () => IDBRequest][] = [];
  for (const name of Object.keys({ ...known, ...declared })) {
    const before = own(known, name) ?? [];
    let wanted = own(declared, name);
    if (wanted === undefined && first === undefined) continue;
    try {
      if (keyPath !== null && (typeof keyPath !== "string" || /^$|\./.test(keyPath)))
        throw new Error("the key is not a simple one");
      const key = keyOf(name, hasOnlyNumbers, hasOnlyTexts);
      if (keyPath !== null && wanted !== undefined) {
        if (!isObject(wanted) || (own(wanted, keyPath) ?? key) !== key)
          throw new Error("does not fit its key");
        wanted = { ...wanted, [keyPath]: key };
      }
      const stored: unknown = await settled(store.get(key));
      const { record, notes: sets } = changeRecord(stored, before, wanted);
      notes[name] = sets;
      if (record === stored) continue;
      changes.push([
        name,
        () => {
          if (record === undefined) return store.delete(key);
          return keyPath === null ? store.put(record, key) : store.put(record);
        },
      ]);
    } catch (error) {
      notes[name] = before;
      report(name, error);
    }
  }
  return {
    notes: Object.fromEntries(Object.entries(notes).filter(([, sets]) => sets.length > 0)),
    apply: () =>
      Promise.all(
        changes.map(([name, change]) =>
          Promise.resolve()
            .then(() => settled(change()))
            .catch((error) => report(name, error)),
        ),
      ),
  };
};

const changeDatabase = async (
  database: IDBDatabase,
  known: Record<string, Record<string, unknown[]>>,
  declared: Record<string, Values>,
  save: (notes: Values) => void,
  report: Report,
) => {
  const names = Object.keys({ ...known, ...declared }).filter((name) => {
    const exists = database.objectStoreNames.contains(name);
    if (!exists && own(declared, name)) report(name, "there is no such store");
    return exists;
  });
  if (names.length === 0) return save({});

  const transaction = database.transaction(names, "readwrite");
  const completed = new Promise<void>((resolve, reject) => {
    transaction.oncomplete = () => resolve();
    transaction.onabort = () => reject(transaction.error);
  });
  try {
    const notes: Values = {};
    const stores = [];
    for (const name of names) {
      const changed = await changeStore(
        transaction.objectStore(name),
        own(known, name) ?? {},
        own(declared, name) ?? {},
        (...parts) => report(name, ...parts),
      );
      if (!isEmpty(changed.notes)) notes[name] = changed.notes;
      stores.push(changed);
    }
    save(notes);
    await Promise.all(stores.map(({ apply }) => apply()));
  } catch (error) {
    completed.catch(() => {});
    transaction.abort();
    throw error;
  }
  await completed;
};

// The browser writes a change to the disk only later, so the values from before stay in the notes
// until a start finds the new one
export const applyIndexedDB = async (all: IndexedDB, report: Report) => {
  const file = fileOf("nixium-indexeddb.json");
  const state = readData(file) as Record<string, Databases<unknown[]>>;
  for (const origin of Object.keys({ ...state, ...all })) {
    const known = own(state, origin) ?? {};
    const declared = own(all, origin) ?? {};
    for (const name of Object.keys({ ...known, ...declared })) {
      const reportHere: Report = (...parts) => report(origin, name, ...parts);
      const save = (notes: Values) => {
        if (isEqual(notes, objectIn(objectIn(state, origin), name))) return;
        const databases = { ...objectIn(state, origin), [name]: notes };
        if (isEmpty(notes)) delete databases[name];
        state[origin] = databases as Databases<unknown[]>;
        if (isEmpty(databases)) delete state[origin];
        writeData(file, state);
      };
      try {
        const database = await open(origin, name);
        if (!database) {
          if (own(declared, name)) reportHere("there is no such database");
          save({});
          continue;
        }
        try {
          await changeDatabase(
            database,
            own(known, name) ?? {},
            (own(declared, name) ?? {}) as Record<string, Values>,
            save,
            reportHere,
          );
        } finally {
          database.close();
        }
      } catch (error) {
        reportHere(error);
      }
    }
  }
};

export const hasIndexedDB = (all: IndexedDB) =>
  !isEmpty(all) || fileOf("nixium-indexeddb.json").exists();
