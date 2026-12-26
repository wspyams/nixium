import {
  type Values,
  isEmpty,
  isEqual,
  isObject,
  merge,
  objectIn,
  own,
  removeStale,
} from "./merge";

export const textOf = (value: unknown): string =>
  typeof value === "string" ? value : JSON.stringify(value);
const parseObject = (text: string) => {
  try {
    const value: unknown = JSON.parse(text);
    if (isObject(value)) return value;
  } catch {
    // The message would show a part of the text
  }
  return undefined;
};

// What is declared, without what the website already has like that and did not get from here
const ownPart = (value: Values, previous: Values[], declared: Values) => {
  const result: Values = {};
  for (const [name, inner] of Object.entries(declared)) {
    if (isObject(inner) && !isEmpty(inner)) {
      const sets = previous.map((set) => objectIn(set, name));
      const part = ownPart(objectIn(value, name), sets, inner);
      if (!isEmpty(part)) result[name] = part;
    } else if (
      previous.some((set) => Object.hasOwn(set, name)) ||
      !isEqual(own(value, name), inner)
    ) {
      result[name] = inner;
    }
  }
  return result;
};

export const changeText = (
  stored: string | null,
  previous: unknown[],
  declared: unknown,
): { text: string | null; note?: unknown } => {
  const sets = previous.filter(isObject);
  const value = stored === null ? undefined : parseObject(stored);
  const isText = previous.some((was) => !isObject(was) && stored === textOf(was));
  const isWhole = value && sets.some((set) => !isEmpty(set) && isEqual(value, set));
  const rest = (value: Values, kept: Values) =>
    sets.reduce((all, set) => removeStale(all, set, kept), value);

  if (declared === undefined) {
    if (isText || isWhole) return { text: null };
    if (!value || isEqual(rest(value, {}), value)) return { text: stored };
    return { text: JSON.stringify(rest(value, {})) };
  }
  if (!isObject(declared)) {
    if (stored !== null && !isWhole && sets.length === previous.length)
      throw new Error("exists already, and not from here");
    return { text: textOf(declared), note: declared };
  }
  const isNew = stored === null || isText;
  if (!isNew && !value) throw new Error("is not a JSON object");
  const before = isNew || !value ? {} : rest(value, declared);
  const after = merge(before, declared, "");
  return {
    text: isNew || !isEqual(after, value) ? JSON.stringify(after) : stored,
    note: ownPart(before, sets, declared),
  };
};
