import assert from "node:assert";
import { readFileSync } from "node:fs";

const parse = (data) =>
  Object.fromEntries(Object.entries(data ?? {}).map(([key, value]) => [key, JSON.parse(value)]));

const cyclic = {};
cyclic.self = cyclic;
for (const value of [new Map(), new Set(), 1n, NaN, cyclic]) assert(!isJSON({ value }));

const cases = JSON.parse(readFileSync(process.argv[1]));
for (const [name, { before, previous = {}, declared = {}, after, fails }] of Object.entries(cases)) {
  const run = () => merge(removeStale(parse(before), previous, declared), declared, name);
  if (fails) assert.throws(run, name);
  else assert.deepStrictEqual(run(), parse(after), name);
}
