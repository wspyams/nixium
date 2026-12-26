// The cases of localstorage.nix for Firefox, one website without its database.
import { readFileSync } from "node:fs";

const isLatin = (key) => /^[\0-\xff]*$/.test(key);
const shorten = (text) => (text.length < 1000 ? text : `${text.length} characters`);

const cases = JSON.parse(readFileSync(process.argv[1]));
for (const name of Object.keys(cases).sort()) {
  const { before = {}, steps } = cases[name];
  const stored = new Map(Object.entries(before));
  const set = (key, text) => (text === null ? stored.delete(key) : stored.set(key, text));
  let known = {};
  for (const { website = {}, declared = {} } of steps) {
    for (const [key, text] of Object.entries(website)) set(key, text);
    let changes;
    try {
      changes = Object.keys({ ...known, ...declared }).map((key) => {
        const text = stored.get(key) ?? null;
        return { key, stored: text, ...changeText(text, own(known, key) ?? [], own(declared, key)) };
      });
    } catch {
      console.log(`${name}: refused`);
      continue;
    }
    known = Object.fromEntries(
      changes.filter(({ note }) => note !== undefined).map(({ key, note }) => [key, [note]]),
    );
    const changed = changes.filter(({ stored, text }) => stored !== text);
    for (const { key, text } of changed) set(key, text);
    console.log(`${name}: ${changed.length > 0 ? "changed" : "same"}`);
    if (changed.length === 0) continue;
    for (const key of [...stored.keys()].sort((a, b) => isLatin(a) - isLatin(b) || (a < b ? -1 : 1)))
      console.log(`  ${key} = ${shorten(stored.get(key))}`);
  }
}
