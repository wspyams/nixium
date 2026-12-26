type Area = {
  get(): Promise<Record<string, unknown>>;
  set(values: Record<string, unknown>): Promise<void>;
};
declare const chrome: { storage: { local: Area; sync: Area } };

const settled = <T>(request: IDBRequest<T>) =>
  new Promise<T>((resolve, reject) => {
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });

const open = (upgrade: (database: IDBDatabase) => void) => {
  const request = indexedDB.open("test", 3);
  request.onupgradeneeded = () => upgrade(request.result);
  return settled(request);
};

const create = async () => {
  for (const area of [chrome.storage.local, chrome.storage.sync])
    await area.set({
      options: { declared: 1, mine: "żółć" },
      list: [1, { a: null }],
      text: "x".repeat(5000),
    });

  const database = await open((database) => {
    database.createObjectStore("counted", { keyPath: "id", autoIncrement: true });
    database.createObjectStore("named");
    database.createObjectStore("indexed").createIndex("size", "size");
  });
  const transaction = database.transaction(database.objectStoreNames, "readwrite");
  const [counted, indexed, named] = Array.from(database.objectStoreNames, (name) =>
    transaction.objectStore(name),
  );
  counted.put({ name: "mine", list: [1, 2.5, "日本"] });
  counted.put({ name: "large", text: "text ".repeat(100000) });
  indexed.put({ size: 5 }, "a");
  named.put({ on: true }, "mine");
  named.put({ date: new Date(5), map: new Map([[1, undefined]]), file: new Blob(["abc"]) }, [
    1,
    "b",
  ]);
  await new Promise((resolve) => (transaction.oncomplete = resolve));
  database.close();
};

const describe = async (value: unknown): Promise<unknown> => {
  if (value instanceof Blob) return `blob ${await value.text()}`;
  if (value instanceof Date) return `date ${value.getTime()}`;
  if (value instanceof Map) return `map ${JSON.stringify([...value])}`;
  if (typeof value === "string" && value.length > 1000) return `${value.length} characters`;
  if (value === null || typeof value !== "object") return value;
  const entries = Object.entries(value).map(
    async ([key, inner]) => [key, await describe(inner)] as const,
  );
  const result = Object.fromEntries(await Promise.all(entries));
  return Array.isArray(value) ? Object.values(result) : result;
};

const read = async () => {
  const local = await describe(await chrome.storage.local.get());
  const sync = await describe(await chrome.storage.sync.get());
  const stores: Record<string, unknown> = {};
  const database = await open(() => {});
  for (const name of database.objectStoreNames) {
    const store = database.transaction(name).objectStore(name);
    const [keys, values] = await Promise.all([
      settled(store.getAllKeys()),
      settled(store.getAll()),
    ]);
    stores[name] = await describe(keys.map((key, i) => [key, values[i]]));
  }
  database.close();
  return { local, sync, indexedDB: stores };
};

// Returns the number that the store gives it
const count = async () => {
  const database = await open(() => {});
  const store = database.transaction("counted", "readwrite").objectStore("counted");
  const number = await settled(store.put({ name: "later" }));
  await settled(store.delete(number));
  database.close();
  return number;
};

// The test calls these by name
Object.assign(globalThis, { create, read, count });
