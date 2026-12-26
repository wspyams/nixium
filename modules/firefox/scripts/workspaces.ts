import { isEqual } from "./merge";
import { type Declared, beforeWindows, settingsOfProfile } from "./profile";
import { changeWorkspaces } from "./workspace";

declare const declared: Declared<
  Record<string, { id: string; name: string; icon?: string; container?: string }>
>;

// After the containers are made
beforeWindows(() => {
  const preference = "floorp.workspaces.v4.store";
  const { prefs } = Services;
  const wanted = Object.values(settingsOfProfile(declared.profiles) ?? declared.shared);
  if (wanted.length === 0) return;
  try {
    const containers: Record<string, [id: number] | undefined> = JSON.parse(
      prefs.getStringPref("nixium.containers", "{}"),
    );
    const workspaces = wanted.map(({ id, container, ...workspace }) => {
      const [userContextId] = (container && containers[container]) || [];
      if (container && !userContextId) Cu.reportError(`nixium: no container is called ${container}`);
      return [id, userContextId ? { ...workspace, userContextId } : workspace] as const;
    });
    const store: unknown = JSON.parse(prefs.getStringPref(preference, "{}"));
    const changed = changeWorkspaces(store, new Map(workspaces));
    if (!isEqual(changed, store)) prefs.setStringPref(preference, JSON.stringify(changed));
  } catch (error) {
    Cu.reportError(`nixium: could not set the workspaces: ${error}`);
  }
});
