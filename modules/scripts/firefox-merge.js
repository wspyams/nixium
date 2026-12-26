const own = (object, key) => (Object.hasOwn(object, key) ? object[key] : undefined);
const pick = (object, test) =>
  Object.fromEntries(Object.entries(object).filter(([key]) => test(key)));

// An extension can also store what JSON does not have, such as a `Map`.
const kindOf = (value) => {
  if (Array.isArray(value)) return "list";
  if (typeof value !== "object" || value === null) return "value";
  return Object.prototype.toString.call(value) === "[object Object]" ? "object" : "other";
};
const hasKeys = (value) => ["object", "list"].includes(kindOf(value));
const isEmpty = (value) => value == null || (hasKeys(value) && Object.keys(value).length === 0);
// A key without a value counts as no key.
const isEqual = (a, b) =>
  a === b ||
  (hasKeys(a) &&
    kindOf(a) === kindOf(b) &&
    own(a, "length") === own(b, "length") &&
    Object.keys({ ...a, ...b }).every((key) => isEqual(own(a, key), own(b, key))));

// Whether a file can hold the value as it is.
const isJSON = (value) => {
  try {
    return isEqual(JSON.parse(JSON.stringify(value)), value);
  } catch {
    return false;
  }
};

// A declared secret is only the path of its file, also in what was set last time.
const isSecret = (value) => kindOf(value) === "object" && Object.hasOwn(value, "_secret");

// Puts in what `read` gives for each secret. One that cannot be read stays as it is stored.
const withSecrets = async (value, read) => {
  if (kindOf(value) !== "object") return value;
  if (isSecret(value)) return read(value._secret);
  const result = {};
  for (const [key, inner] of Object.entries(value)) {
    const found = await withSecrets(inner, read);
    if (found !== undefined) result[key] = found;
  }
  return result;
};

// What a file can hold as a secret.
const secretIn = (content) => content.replace(/\n$/, "") || undefined;

// What is set of `declared`: a secret that could not be read is only there if it was set before.
const setOf = (declared, values, previous) => {
  const result = {};
  for (const [key, value] of Object.entries(declared)) {
    const before = previous.map((set) => own(set, key));
    if (isSecret(value)) {
      if (own(values, key) === undefined && !before.some(isSecret)) continue;
      result[key] = value;
    } else if (kindOf(value) === "object") {
      const objects = before.filter((set) => kindOf(set) === "object");
      result[key] = setOf(value, own(values, key) ?? {}, objects);
    } else result[key] = value;
  }
  return result;
};

const withoutSecrets = (value, declared) => {
  if (isSecret(declared)) return undefined;
  if (kindOf(value) !== "object" || kindOf(declared) !== "object") return value;
  const entries = Object.entries(value).map(([key, inner]) => [
    key,
    withoutSecrets(inner, own(declared, key)),
  ]);
  return Object.fromEntries(entries.filter(([, inner]) => inner !== undefined));
};

// Removes what is no longer declared, or declared as another kind, if it still is as it was set.
// Everything else came from the user or the extension.
const removeStale = (value, previous, declared) => {
  if (kindOf(value) !== "object") return value;
  const result = { ...value };
  for (const [key, was] of Object.entries(previous)) {
    if (!Object.hasOwn(value, key)) continue;
    if (isSecret(was)) {
      if (!isSecret(own(declared, key))) delete result[key];
      continue;
    }
    const stays = Object.hasOwn(declared, key) && kindOf(was) === kindOf(declared[key]);
    if (kindOf(was) === "object" && !isEmpty(was))
      result[key] = removeStale(value[key], was, stays ? declared[key] : {});
    else if (!stays && isEqual(value[key], was)) delete result[key];
  }
  return result;
};

const merge = (value, declared, name) => {
  // An extension can keep all its settings in one string, or turn a value into a list or an object.
  if (kindOf(value) !== kindOf(declared) && !isEmpty(value))
    throw new Error(`${name}: is ${kindOf(value)}, declared as ${kindOf(declared)}`);
  if (kindOf(declared) !== "object") return declared;
  const result = { ...value };
  for (const [key, inner] of Object.entries(declared))
    result[key] = merge(own(result, key), inner, `${name}/${key}`);
  return result;
};

// The values of `keys` without the secrets that `previous` put in.
const toBackUp = (before, previous, keys) =>
  previous.reduce(withoutSecrets, pick(before, (key) => keys.includes(key)));

// The top-level values that change, with `undefined` for those to remove. `previous` has every set
// that can be in there, and `values` is `declared` with its secrets.
const changesOf = (before, previous, declared, values, name) => {
  const rest = previous.reduce((value, was) => removeStale(value, was, declared), before);
  const after = merge(rest, values, name);
  return Object.keys({ ...before, ...after })
    .filter((key) => !isEqual(own(before, key), own(after, key)))
    .map((key) => [key, own(after, key)]);
};
