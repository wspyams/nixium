import assert from "node:assert";
import { readFileSync, statSync } from "node:fs";

const parse = (data) =>
  Object.fromEntries(Object.entries(data ?? {}).map(([key, value]) => [key, JSON.parse(value)]));

const cyclic = {};
cyclic.self = cyclic;
for (const value of [new Map(), new Set(), 1n, NaN, cyclic]) assert(!isJSON({ value }));

const text = new TextDecoder("utf-8", { fatal: true });
const read = (path) => {
  try {
    if (statSync(path).isFile()) return secretIn(text.decode(readFileSync(path)));
  } catch {}
};
const cases = JSON.parse(readFileSync(process.argv[1]));
for (const [name, { before, previous = {}, declared = {}, after, fails }] of Object.entries(cases)) {
  const values = await withSecrets(declared, read);
  const run = () => merge(removeStale(parse(before), previous, declared), values, name);
  if (fails) assert.throws(run, name);
  else assert.deepStrictEqual(run(), parse(after), name);
}

const secret = { a: { _secret: "/a" }, b: { c: { _secret: "/c" } } };
assert.deepStrictEqual(await withSecrets(secret, () => undefined), { b: {} });
assert.deepStrictEqual(toBackUp({ a: 1, b: { c: 2, d: 3 }, e: 4 }, [secret], ["a", "b"]), { b: { d: 3 } });
// Only what was read, or was there before
assert.deepStrictEqual(setOf(secret, { b: {} }, [{ a: { _secret: "/old" } }]), { a: secret.a, b: {} });
