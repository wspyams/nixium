import { type Values, isEmpty, isObject, merge, objectIn, own, removeStale } from "./merge";

// Puts the defaults where something was removed, because the browser drops all settings if one that
// it needs is missing. An entry that is not among the defaults, such as a shortcut, is only removed
// as a whole
const complete = (rest: Values, before: Values, defaults: Values): Values => {
  const result: Values = {};
  for (const [key, value] of Object.entries(before)) {
    const left = own(rest, key);
    const inner =
      isObject(left) && isObject(value) ? complete(left, value, objectIn(defaults, key)) : left;
    if (Object.hasOwn(defaults, key)) result[key] = inner === undefined ? defaults[key] : inner;
    else if (isObject(inner) && isObject(value) && !isEmpty(value)) {
      const isTorn = Object.keys(value).some((name) => !isObject(value[name]) && !Object.hasOwn(inner, name));
      if (!isEmpty(inner)) result[key] = isTorn ? value : inner;
    } else if (inner !== undefined) result[key] = inner;
  }
  return result;
};

export const changeSettings = (
  stored: unknown,
  previous: Values,
  declared: Values,
  defaults: Values,
): Values => {
  const before = stored ?? defaults;
  if (!isObject(before)) throw new Error("is not a JSON object");
  const version = own(before, "schemaVersion");
  if (version !== undefined && version !== own(defaults, "schemaVersion"))
    throw new Error(`has the unknown version ${version}`);
  return merge(complete(removeStale(before, previous, declared), before, defaults), declared, "");
};
