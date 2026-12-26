// The same as `change` for Chromium in localstorage.cc. `previous` has every value that can be there
// from here.
const textOf = (value) => (typeof value === "string" ? value : JSON.stringify(value));
const parseObject = (text) => {
  try {
    const value = JSON.parse(text);
    if (kindOf(value) === "object") return value;
  } catch {
    // The message would show a part of the text.
  }
  return undefined;
};

// What is declared, without what the website already has like that and did not get from here.
const ownPart = (value, previous, declared) => {
  const result = {};
  for (const [name, inner] of Object.entries(declared)) {
    if (kindOf(inner) === "object" && !isEmpty(inner)) {
      const objects = [own(value, name), ...previous.map((set) => own(set, name))].map((object) =>
        kindOf(object) === "object" ? object : {},
      );
      const part = ownPart(objects[0], objects.slice(1), inner);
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

// Gives the text that a key should have, or null for none, and what of it is from here.
const changeText = (stored, previous, declared) => {
  const isObject = (value) => kindOf(value) === "object";
  const sets = previous.filter(isObject);
  const value = parseObject(stored);
  const isText = previous.some((was) => !isObject(was) && stored === textOf(was));
  const isWhole = value && sets.some((set) => !isEmpty(set) && isEqual(value, set));
  const rest = (kept) => sets.reduce((all, set) => removeStale(all, set, kept), value);

  if (declared === undefined) {
    if (isText || isWhole) return { text: null };
    if (!value || isEqual(rest({}), value)) return { text: stored };
    return { text: JSON.stringify(rest({})) };
  }
  if (!isObject(declared)) {
    if (stored !== null && !isWhole && sets.length === previous.length)
      throw new Error("exists already, and not from here");
    return { text: textOf(declared), note: declared };
  }
  const isNew = stored === null || isText;
  if (!isNew && !value) throw new Error("is not a JSON object");
  const before = isNew ? {} : rest(declared);
  const after = merge(before, declared, "");
  return {
    text: isNew || !isEqual(after, value) ? JSON.stringify(after) : stored,
    note: ownPart(before, sets, declared),
  };
};
