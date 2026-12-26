import { readFileSync, statSync } from "node:fs";
import { expect, test } from "vitest";
import {
  type Values,
  isJSON,
  merge,
  newSecrets,
  ownPart,
  removeStale,
  secretIn,
  setIn,
  setOf,
  toBackUp,
  withSecrets,
} from "../../modules/firefox/scripts/merge";

type Stored = Record<string, string>;
type Case = {
  before?: Stored;
  previous?: Values;
  declared?: Values;
  after?: Stored | null;
  fails?: boolean;
};
// Those of ../checks/storage/extension
const cases: Record<string, Case> = JSON.parse(readFileSync(process.env.CASES!, "utf8"));

const parse = (data: Stored | null = {}): Values =>
  Object.fromEntries(Object.entries(data ?? {}).map(([key, value]) => [key, JSON.parse(value)]));

const text = new TextDecoder("utf-8", { fatal: true });
const read = (path: string) => {
  try {
    if (statSync(path).isFile()) return secretIn(text.decode(readFileSync(path)));
  } catch {}
};

test.each(Object.entries(cases))(
  "%s",
  async (name, { before, previous = {}, declared = {}, after, fails }) => {
    const values = await withSecrets(declared, read);
    const run = () => merge(removeStale(parse(before), previous, declared), values, name);
    if (fails) expect(run).toThrow();
    else expect(run()).toStrictEqual(parse(after));
  },
);

test("a backup has only what JSON can hold", () => {
  const cyclic: Values = {};
  cyclic.self = cyclic;
  for (const value of [new Map(), new Set(), NaN, cyclic]) expect(isJSON({ value })).toBe(false);
});

const secret = { a: { _secret: "/a" }, b: { c: { _secret: "/c" } } };

test("a secret that cannot be read is left out", async () => {
  expect(await withSecrets(secret, () => undefined)).toStrictEqual({ b: {} });
});

test("a backup has no secrets", () => {
  const before = { a: 1, b: { c: 2, d: 3 }, e: 4 };
  expect(toBackUp(before, [secret], ["a", "b"])).toStrictEqual({ b: { d: 3 } });
});

test("what was there before is not from here", () => {
  const before = { same: 1, options: { mine: 1, both: 2 }, token: "text" };
  const declared = { same: 1, options: { both: 2, new: 3 }, token: secret.a, empty: {} };
  const set = ownPart(before, [], declared);
  expect(set).toStrictEqual({ options: { new: 3 }, token: secret.a, empty: {} });
  const after = merge(before, { ...declared, token: "text" }, "");
  expect(removeStale(after, set, {})).toStrictEqual({ same: 1, options: { mine: 1, both: 2 } });
  expect(ownPart(after, [set], declared)).toStrictEqual(set);
  expect(ownPart({ a: 2, b: 1 }, [{ a: 1, b: 1 }], { a: 2, b: 2 })).toStrictEqual({ b: 2 });
});

test("a secret can become the same text", () => {
  const before = { a: "text", b: { c: "text" } };
  const declared = { a: "text", b: { c: "text" } };
  expect(setIn(before, [secret], declared, declared)).toStrictEqual(declared);
});

test("only a new secret that was read needs a backup", () => {
  const values = { a: "text", b: { c: "text" } };
  const before = { a: "mine" };
  expect(newSecrets(setIn(before, [], secret, values), [])).toStrictEqual(["a", "b"]);
  expect(newSecrets(setIn(before, [], secret, { b: {} }), [])).toStrictEqual([]);
  expect(newSecrets(setIn(values, [secret], { ...secret, d: 1 }, values), [secret])).toStrictEqual([]);
  expect(newSecrets({ b: { ...secret.b, d: secret.a } }, [secret])).toStrictEqual(["b"]);
});

test("a secret is set if it was read, or was there before", () => {
  const set = setOf(secret, { b: {} }, [{ a: { _secret: "/old" } }]);
  expect(set).toStrictEqual({ a: secret.a, b: {} });
});
