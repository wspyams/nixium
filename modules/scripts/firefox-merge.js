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

// Removes what is no longer declared, or declared as another kind, if it still is as it was set.
// Everything else came from the user or the extension.
const removeStale = (value, previous, declared) => {
  if (kindOf(value) !== "object") return value;
  const result = { ...value };
  for (const [key, was] of Object.entries(previous)) {
    if (!Object.hasOwn(value, key)) continue;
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

// The top-level values that change, with `undefined` for those to remove. `previous` has every set
// that can be in there.
const changesOf = (before, previous, declared, name) => {
  const rest = previous.reduce((value, was) => removeStale(value, was, declared), before);
  const after = merge(rest, declared, name);
  return Object.keys({ ...before, ...after })
    .filter((key) => !isEqual(own(before, key), own(after, key)))
    .map((key) => [key, own(after, key)]);
};
