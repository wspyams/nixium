export type Values = Record<string, unknown>;
export type Change = [key: string, value: unknown];
type Secret = { _secret: string };
type Read = (path: string) => string | undefined | Promise<string | undefined>;

export const own = <T>(object: Record<string, T>, key: string): T | undefined =>
  Object.hasOwn(object, key) ? object[key] : undefined;
export const pick = (object: Values, test: (key: string) => boolean): Values =>
  Object.fromEntries(Object.entries(object).filter(([key]) => test(key)));

// An extension can also store what JSON does not have, such as a `Map`
const kindOf = (value: unknown) => {
  if (Array.isArray(value)) return "list";
  if (typeof value !== "object" || value === null) return "value";
  return Object.prototype.toString.call(value) === "[object Object]" ? "object" : "other";
};
export const isObject = (value: unknown): value is Values => kindOf(value) === "object";
const hasKeys = (value: unknown): value is Values => ["object", "list"].includes(kindOf(value));
export const objectIn = (object: Values, key: string): Values => {
  const value = own(object, key);
  return isObject(value) ? value : {};
};
export const isEmpty = (value: unknown) =>
  value == null || (hasKeys(value) && Object.keys(value).length === 0);
// A key without a value counts as no key
export const isEqual = (a: unknown, b: unknown): boolean =>
  a === b ||
  (hasKeys(a) &&
    hasKeys(b) &&
    kindOf(a) === kindOf(b) &&
    own(a, "length") === own(b, "length") &&
    Object.keys({ ...a, ...b }).every((key) => isEqual(own(a, key), own(b, key))));

export const isJSON = (value: unknown) => {
  try {
    return isEqual(JSON.parse(JSON.stringify(value)), value);
  } catch {
    return false;
  }
};

const isSecret = (value: unknown): value is Secret =>
  isObject(value) && Object.hasOwn(value, "_secret");

const hasNewSecret = (value: unknown, previous: unknown[]): boolean =>
  isSecret(value)
    ? !previous.some(isSecret)
    : isObject(value) &&
      Object.entries(value).some(([key, inner]) =>
        hasNewSecret(
          inner,
          previous.filter(isObject).map((other) => own(other, key)),
        ),
      );

export const withSecrets = async (values: Values, read: Read): Promise<Values> => {
  const result: Values = {};
  for (const [key, value] of Object.entries(values)) {
    if (isSecret(value)) {
      const text = await read(value._secret);
      if (text !== undefined) result[key] = text;
    } else result[key] = isObject(value) ? await withSecrets(value, read) : value;
  }
  return result;
};

export const secretIn = (content: string) => content.replace(/\n$/, "") || undefined;

export const setOf = (declared: Values, values: Values, previous: Values[]) => {
  const result: Values = {};
  for (const [key, value] of Object.entries(declared)) {
    const before = previous.map((set) => own(set, key));
    if (isSecret(value)) {
      if (own(values, key) === undefined && !before.some(isSecret)) continue;
      result[key] = value;
    } else if (isObject(value)) {
      result[key] = setOf(value, objectIn(values, key), before.filter(isObject));
    } else result[key] = value;
  }
  return result;
};

export const ownPart = (value: Values, previous: Values[], declared: Values) => {
  const result: Values = {};
  for (const [name, inner] of Object.entries(declared)) {
    if (isObject(inner) && !isEmpty(inner)) {
      const sets = previous.map((set) => objectIn(set, name));
      const part = ownPart(objectIn(value, name), sets, inner);
      if (!isEmpty(part)) result[name] = part;
    } else if (
      !isEqual(own(value, name), inner) ||
      previous.some((set) => Object.hasOwn(set, name) && isEqual(set[name], inner))
    ) {
      result[name] = inner;
    }
  }
  return result;
};

const withoutSecrets = (values: Values, declared: Values): Values =>
  Object.fromEntries(
    Object.entries(values)
      .filter(([key, value]) => value !== undefined && !isSecret(own(declared, key)))
      .map(([key, value]) => {
        const was = own(declared, key);
        return [key, isObject(value) && isObject(was) ? withoutSecrets(value, was) : value];
      }),
  );

// Removes what is no longer declared, or declared as another kind, if it still is as it was set.
// Everything else came from the user or the extension
export const removeStale = (value: Values, previous: Values, declared: Values) => {
  const result = { ...value };
  for (const [key, was] of Object.entries(previous)) {
    if (!Object.hasOwn(value, key)) continue;
    if (isSecret(was)) {
      if (!isSecret(own(declared, key))) delete result[key];
      continue;
    }
    const stays = Object.hasOwn(declared, key) && kindOf(was) === kindOf(declared[key]);
    const inner = value[key];
    if (isObject(was) && !isEmpty(was)) {
      if (isObject(inner)) result[key] = removeStale(inner, was, objectIn(declared, key));
    } else if (!stays && isEqual(inner, was)) delete result[key];
  }
  return result;
};

const withoutStale = (value: Values, previous: Values[], declared: Values) =>
  previous.reduce((rest, was) => removeStale(rest, was, declared), value);

export const merge = (values: Values, declared: Values, name: string) => {
  const result = { ...values };
  for (const [key, inner] of Object.entries(declared))
    result[key] = mergeValue(own(result, key), inner, `${name}/${key}`);
  return result;
};
const mergeValue = (value: unknown, declared: unknown, name: string): unknown => {
  // An extension can keep all its settings in one string, or turn a value into a list or an object
  if (kindOf(value) !== kindOf(declared) && !isEmpty(value))
    throw new Error(`${name}: is ${kindOf(value)}, declared as ${kindOf(declared)}`);
  return isObject(declared) ? merge(isObject(value) ? value : {}, declared, name) : declared;
};

export const setIn = (before: Values, previous: Values[], declared: Values, values: Values) =>
  ownPart(withoutStale(before, previous, declared), previous, setOf(declared, values, previous));

export const newSecrets = (set: Values, previous: Values[]) =>
  Object.keys(set).filter((key) => hasNewSecret({ [key]: set[key] }, previous));

export const toBackUp = (before: Values, previous: Values[], keys: string[]) =>
  previous.reduce(
    withoutSecrets,
    pick(before, (key) => keys.includes(key)),
  );

export const changesOf = (
  before: Values,
  previous: Values[],
  declared: Values,
  values: Values,
  name: string,
): Change[] => {
  const rest = withoutStale(before, previous, declared);
  const after = merge(rest, values, name);
  return Object.keys({ ...before, ...after })
    .filter((key) => !isEqual(own(before, key), own(after, key)))
    .map((key) => [key, own(after, key)]);
};
