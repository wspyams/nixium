import { expect, test } from "vitest";
import { keysOf } from "../../modules/firefox/scripts/zen-keyboard";
import { zenTheme } from "../../modules/firefox/scripts/zen-workspaces";

test("writes keys as Zen does", () => {
  expect(keysOf({ key: "y", modifiers: ["shift", "ctrl", "shift"] })).toEqual({
    modifiers: "accel,shift",
    key: "Y",
  });
  expect(keysOf({ key: "VK_F2", modifiers: [] })).toEqual({ keycode: "VK_F2" });
  expect(keysOf({ key: null, modifiers: ["alt"] })).toEqual({});
});

test("makes the first color the main one", () => {
  const { gradientColors } = zenTheme({
    colors: ["#ff8000", "#000080"],
    opacity: 0.5,
    texture: 0,
    textureType: "grain",
  });
  expect(gradientColors).toMatchObject([
    { c: [255, 128, 0], isPrimary: true, lightness: 100 },
    { c: [0, 0, 128], isPrimary: false, lightness: 50 },
  ]);
});
