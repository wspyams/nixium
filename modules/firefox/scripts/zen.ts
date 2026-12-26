import { type Declared, onProfile, settingsOfProfile } from "./profile";
import { type Shortcut, applyShortcuts } from "./zen-keyboard";
import { type Mod, applyMods } from "./zen-mods";
import { type Workspace, applyWorkspaces } from "./zen-workspaces";

declare const declared: Declared<{
  keyboardShortcuts?: Record<string, Shortcut>;
  mods?: Record<string, Mod>;
  workspaces?: Record<string, Workspace>;
}>;

onProfile(() => {
  const { keyboardShortcuts, mods, workspaces } =
    settingsOfProfile(declared.profiles) ?? declared.shared;

  // Before Zen reads them
  if (mods)
    try {
      applyMods(mods);
    } catch (error) {
      Cu.reportError(`nixium: could not change the mods: ${error}`);
    }

  const topic = "browser-delayed-startup-finished";
  const onWindow = async (window: ZenWindow) => {
    // A private window has a workspace of its own
    if (window.gZenWorkspaces.privateWindowOrDisabled) return;
    Services.obs.removeObserver(onWindow, topic);
    await window.gZenWorkspaces.promiseInitialized;
    if (workspaces)
      await applyWorkspaces(window, workspaces).catch((error) =>
        Cu.reportError(`nixium: could not change the workspaces: ${error}`),
      );
    if (keyboardShortcuts)
      await applyShortcuts(window, keyboardShortcuts).catch((error) =>
        Cu.reportError(`nixium: could not change the keyboard shortcuts: ${error}`),
      );
  };
  Services.obs.addObserver(onWindow, topic);
});
