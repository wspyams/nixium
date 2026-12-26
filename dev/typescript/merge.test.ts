import { readFileSync, statSync } from "node:fs";
import { expect, test } from "vitest";
import {
  type Values,
  isJSON,
  merge,
  removeStale,
  secretIn,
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
// Those of ../checks/storage.nix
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

test("a secret is set if it was read, or was there before", () => {
  const set = setOf(secret, { b: {} }, [{ a: { _secret: "/old" } }]);
  expect(set).toStrictEqual({ a: secret.a, b: {} });
});
