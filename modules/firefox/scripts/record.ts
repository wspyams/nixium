import { isEqual, merge, removeStale } from "./merge";

export const changeRecord = (
  stored: unknown,
  known: unknown[],
  declared: unknown,
): { record: unknown; notes: unknown[] } => {
  if (declared === undefined)
    return known.some((value) => isEqual(stored, value))
      ? { record: undefined, notes: known }
      : { record: stored, notes: [] };
  if (declared === null) throw new Error("null is not a record");
  if (stored === undefined) return { record: declared, notes: withLast(known, declared) };
  if (known.length === 0) throw new Error("exists already, and not from here");
  const wanted = { "": declared };
  const rest = known.reduce<Record<string, unknown>>(
    (all, value) => removeStale(all, { "": value }, wanted),
    { "": stored },
  );
  const record = merge(rest, wanted, "")[""];
  return isEqual(record, stored)
    ? { record: stored, notes: [declared] }
    : { record, notes: withLast(known, declared) };
};

const withLast = (known: unknown[], declared: unknown) => [
  ...known.filter((value) => !isEqual(value, declared)),
  declared,
];

export const keyOf = (name: string, hasOnlyNumbers: boolean, hasOnlyTexts: boolean) => {
  const number = Number(name);
  const isNumber = String(number) === name && Number.isFinite(number);
  if (hasOnlyNumbers) {
    if (!isNumber) throw new Error("this store has numbers as its keys");
    return number;
  }
  if (isNumber && !hasOnlyTexts) throw new Error("can be a number or a text in this store");
  return name;
};
