import { readFileSync } from "node:fs";
import { expect, test } from "vitest";
import { type Note, changeCookie, isCookieValue } from "../../modules/firefox/scripts/cookie";
import { secretIn } from "../../modules/firefox/scripts/merge";

type Step = {
  website?: string | null;
  declared?: string;
  secret?: string | null;
  path?: string;
  httpOnly?: boolean;
  expires?: number;
};
type Stored = { value: string; httpOnly?: boolean };
// Those of ../checks/storage/cookies for Firefox
const cases: Record<string, Step[]> = JSON.parse(readFileSync(process.env.CASES!, "utf8"));
const blocks = readFileSync(process.env.EXPECTED!, "utf8").split(/^(?=\S)/m);

const hash = (value: string) => `hash of ${value}`;

test.each(Object.entries(cases))("%s", (name, steps) => {
  const stored = new Map<string, Stored>();
  let known = new Map<string, Note[]>();
  let actual = "";
  for (const { website, declared, secret, path = "/", httpOnly = false, expires } of steps) {
    if (website !== undefined) stored.delete("/");
    if (typeof website === "string") stored.set("/", { value: website });
    const isDeclared = (declared !== undefined || secret !== undefined) && !expires;
    const text = declared ?? secretIn(secret ?? "");
    const value = text !== undefined && isCookieValue(text) ? text : undefined;
    const next = new Map<string, Note[]>();
    let isRefused = false;
    for (const key of new Set([...known.keys(), ...(isDeclared ? [path] : [])])) {
      const before = known.get(key) ?? [];
      next.set(key, before);
      const isWanted = isDeclared && key === path;
      if (isWanted && value === undefined) continue;
      const current = stored.get(key)?.value;
      try {
        const { change, notes } = changeCookie(
          current === undefined ? undefined : hash(current),
          before,
          isWanted ? { value: hash(value!), httpOnly } : undefined,
        );
        next.set(key, notes);
        if (change === "set") stored.set(key, { value: value!, httpOnly });
        if (change === "remove") stored.delete(key);
      } catch {
        isRefused = true;
      }
    }
    known = new Map([...next].filter(([, notes]) => notes.length > 0));
    actual += `${name}: ${isRefused ? "refused" : "done"}\n`;
    for (const [path, { value, httpOnly }] of stored)
      actual += `  ${path} ${value}${httpOnly ? " httpOnly" : ""}\n`;
  }
  expect(actual).toBe(blocks.filter((block) => block.startsWith(`${name}: `)).join(""));
});

test("a change that did not reach the disk is made again", () => {
  const [a, b] = ["a", "b"].map((value) => ({ value: hash(value) }));
  const { notes } = changeCookie(hash("a"), [a], b);
  expect(notes).toEqual([a, b]);
  expect(changeCookie(hash("a"), notes, b)).toEqual({ change: "set", notes });
  expect(changeCookie(hash("b"), notes, b).notes).toEqual([b]);
  expect(changeCookie(hash("a"), notes, undefined)).toEqual({ change: "remove", notes });
  expect(changeCookie(hash("rotated"), notes, b)).toEqual({ notes: [b] });
});
