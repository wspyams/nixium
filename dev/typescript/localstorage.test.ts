import { readFileSync } from "node:fs";
import { expect, test } from "vitest";
import { type Values, own } from "../../modules/firefox/scripts/merge";
import { changeText } from "../../modules/firefox/scripts/website";

type Step = { website?: Record<string, string | null>; declared?: Values };
type Case = { before?: Record<string, string>; steps: Step[] };
// Those of ../checks/storage/localstorage for Firefox, one website without its database
const cases: Record<string, Case> = JSON.parse(readFileSync(process.env.CASES!, "utf8"));
const blocks = readFileSync(process.env.EXPECTED!, "utf8").split(/^(?=\S)/m);

const expected = (name: string) =>
  blocks
    .filter((block) => block.startsWith(`${name}: `) && !block.startsWith(`${name}: replaced `))
    .map((block) => block.replace(/: https:.*/, ": refused"))
    .join("");

const isLatin = (key: string) => /^[\0-\xff]*$/.test(key);
const compare = (a: string, b: string) =>
  Number(isLatin(a)) - Number(isLatin(b)) || (a < b ? -1 : 1);

test.each(Object.entries(cases))("%s", (name, { before = {}, steps }) => {
  const stored = new Map(Object.entries(before));
  const set = (key: string, text: string | null) =>
    text === null ? stored.delete(key) : stored.set(key, text);
  let known: Record<string, unknown[]> = {};
  let actual = "";
  for (const { website = {}, declared = {} } of steps) {
    for (const [key, text] of Object.entries(website)) set(key, text);
    let changes;
    try {
      changes = Object.keys({ ...known, ...declared }).map((key) => {
        const text = stored.get(key) ?? null;
        return {
          key,
          stored: text,
          ...changeText(text, own(known, key) ?? [], own(declared, key)),
        };
      });
    } catch {
      actual += `${name}: refused\n`;
      continue;
    }
    known = Object.fromEntries(
      changes.filter(({ note }) => note !== undefined).map(({ key, note }) => [key, [note]]),
    );
    const changed = changes.filter(({ stored, text }) => stored !== text);
    for (const { key, text } of changed) set(key, text);
    actual += `${name}: ${changed.length > 0 ? "changed" : "same"}\n`;
    if (changed.length === 0) continue;
    for (const key of [...stored.keys()].sort(compare)) actual += `  ${key} = ${stored.get(key)}\n`;
  }
  expect(actual).toBe(expected(name));
});
