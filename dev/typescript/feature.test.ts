import { expect, test } from "vitest";
import { changeSettings } from "../../modules/firefox/scripts/feature";
import { changeWorkspaces } from "../../modules/firefox/scripts/workspace";

const shortcut = (key: string) => ({ action: "reload", key, modifiers: { alt: false } });
const defaults = {
  schemaVersion: 2,
  size: 3,
  look: { color: "red", bold: false },
  shortcuts: { zen: shortcut("Z") },
};

test("a browser without settings gets all of them", () => {
  expect(changeSettings(undefined, {}, { look: { bold: true } }, defaults)).toStrictEqual({
    ...defaults,
    look: { color: "red", bold: true },
  });
});

test("what is not declared stays", () => {
  const stored = { size: 5, look: { color: "blue" }, mine: [1], shortcuts: {} };
  expect(changeSettings(stored, {}, { look: { bold: true } }, defaults)).toStrictEqual({
    ...stored,
    look: { color: "blue", bold: true },
  });
});

test("what is no longer declared gets its default, unless it changed since", () => {
  const stored = { size: 5, look: { color: "blue", bold: true }, shortcuts: { a: shortcut("A") } };
  const previous = { size: 4, look: { bold: true }, shortcuts: { a: shortcut("A") } };
  expect(changeSettings(stored, previous, {}, defaults)).toStrictEqual({
    size: 5,
    look: { color: "blue", bold: false },
    shortcuts: {},
  });
});

test("an entry that changed since stays complete", () => {
  const stored = { shortcuts: { a: shortcut("B") } };
  const previous = { shortcuts: { a: shortcut("A") } };
  expect(changeSettings(stored, previous, {}, defaults)).toStrictEqual(stored);
});

test("an unknown format is refused", () => {
  for (const stored of [[], "text", { schemaVersion: 3 }, { look: "red" }])
    expect(() => changeSettings(stored, {}, { look: { bold: true } }, defaults)).toThrow();
});

test("a workspace is added after the others, and changed in its place", () => {
  const mine = { name: "Mine", userContextId: 3 };
  const store = { defaultID: "a", data: [["a", mine]], order: ["a"] };
  const added = changeWorkspaces(store, new Map([["b", { name: "Work" }]]));
  const work = { name: "Work", userContextId: 0, isSelected: null, isDefault: null };
  expect(added).toStrictEqual({ ...store, data: [["a", mine], ["b", work]], order: ["a", "b"] });
  const changed = changeWorkspaces(added, new Map([["a", { name: "Job" }]]));
  expect(changed.data).toStrictEqual([
    ["a", { ...mine, name: "Job" }],
    ["b", work],
  ]);
  expect(changeWorkspaces({}, new Map([["b", { name: "Work" }]])).defaultID).toBe("b");
});

test("workspaces in an unknown format are refused", () => {
  for (const store of [[], { data: { a: {} } }, { data: ["a"] }])
    expect(() => changeWorkspaces(store, new Map())).toThrow();
});
