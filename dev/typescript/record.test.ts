import { expect, test } from "vitest";
import { changeRecord, keyOf } from "../../modules/firefox/scripts/record";

test("sets a record, changes it with the declaration and removes it", () => {
  const a = { theme: { dark: true } };
  const b = { theme: { size: 1 } };
  expect(changeRecord(undefined, [], a)).toEqual({ record: a, notes: [a] });
  expect(changeRecord(a, [a], a)).toEqual({ record: a, notes: [a] });
  expect(changeRecord(a, [a], b)).toEqual({ record: b, notes: [a, b] });
  expect(changeRecord(a, [a, b], b)).toEqual({ record: b, notes: [a, b] });
  expect(changeRecord(b, [a, b], b)).toEqual({ record: b, notes: [b] });
  expect(changeRecord(b, [a, b], undefined)).toEqual({ record: undefined, notes: [a, b] });
});

test("keeps what the website changed", () => {
  const date = new Date(5);
  const stored = { theme: { dark: false, size: 1 }, date };
  expect(changeRecord(stored, [{ theme: { dark: true, size: 1 } }], { theme: {} })).toEqual({
    record: { theme: { dark: false }, date },
    notes: [{ theme: { dark: true, size: 1 } }, { theme: {} }],
  });
  expect(changeRecord(stored, [{ theme: { dark: true } }], undefined)).toEqual({
    record: stored,
    notes: [],
  });
});

test("refuses a record that is not from here or of another kind", () => {
  expect(() => changeRecord({ a: 1 }, [], { a: 1 })).toThrow("not from here");
  expect(() => changeRecord([1], [{ a: 1 }], { a: 1 })).toThrow("is list");
  expect(() => changeRecord(undefined, [], null)).toThrow("null");
});

test("finds out whether a key is a number", () => {
  expect(keyOf("a", false, false)).toBe("a");
  expect(keyOf("5", false, true)).toBe("5");
  expect(keyOf("-1.5", true, false)).toBe(-1.5);
  expect(() => keyOf("05", true, false)).toThrow("numbers");
  expect(() => keyOf("a", true, false)).toThrow("numbers");
  expect(() => keyOf("5", false, false)).toThrow("number or a text");
});
