import { isEqual, own } from "./merge";

type Theme = { colors: string[]; opacity: number; texture: number; textureType: string };
export type Workspace = {
  id: string;
  name: string;
  icon?: string;
  container?: string;
  theme?: Theme;
  position?: number;
};
type Fields = Partial<Omit<ZenWorkspace, "uuid">>;
type Known = { id: string; isNew: boolean; set: Fields; before: Fields };

const parse = <T>(name: string): Record<string, T> => {
  try {
    return JSON.parse(Services.prefs.getStringPref(name, "{}"));
  } catch {
    return {};
  }
};

export const zenTheme = ({ colors, opacity, texture, textureType }: Theme): ZenTheme => ({
  type: "gradient",
  gradientColors: colors.map((color, index) => {
    const c = [1, 3, 5].map((start) => Number.parseInt(color.slice(start, start + 2), 16));
    return {
      c,
      isCustom: false,
      algorithm: "floating",
      isPrimary: index === 0,
      lightness: Math.round((Math.max(...c) / 255) * 100),
      type: "explicit-lightness",
    };
  }),
  opacity,
  texture,
  textureType,
});

const isUsed = (window: ZenWindow, bookmarks: object, id: string) => {
  const session = JSON.stringify(
    window.SessionStore.getCurrentState(true),
    (key, value: { zenIsEmpty?: boolean; groupId?: string } | null) => {
      const isEmptyTab = value?.zenIsEmpty && !value.groupId;
      return isEmptyTab || ["spaces", "activeZenSpace"].includes(key) ? undefined : value;
    },
  );
  const routing = window.gZenSpaceRoutingManager;
  const routes = JSON.stringify([routing.getAllRoutes(), routing.getDefaultExternalRoute()]);
  return session.includes(id) || routes.includes(id) || Object.hasOwn(bookmarks, id);
};

export const applyWorkspaces = async (
  window: ZenWindow,
  workspaces: Record<string, Workspace>,
) => {
  // First, because the user could open a tab in between
  const bookmarks = await window.ZenWorkspaceBookmarksStorage.getBookmarkGuidsByWorkspace();

  const preference = "nixium.workspaces";
  const known = parse<Known>(preference);
  const containers = parse<[id: number]>("nixium.containers");
  const old = window.gZenWorkspaces.getWorkspaces();
  const spaces = [...old];

  const fieldsOf = ({ name, icon, container, theme }: Workspace): Fields => {
    const containerTabId = container === undefined ? undefined : own(containers, container)?.[0];
    if (container !== undefined && containerTabId === undefined)
      Cu.reportError(`nixium: the container ${container} of a workspace does not exist`);
    return {
      name,
      ...(icon !== undefined && { icon }),
      ...(containerTabId !== undefined && { containerTabId }),
      ...(theme && { theme: zenTheme(theme) }),
    };
  };

  const reserved = new Set([
    ...Object.values(known).map(({ id }) => id),
    ...Object.values(workspaces).map(({ id }) => id),
  ]);
  const positions = new Map<string, number>();
  for (const [key, workspace] of Object.entries(workspaces)) {
    const was = own(known, key);
    const fields = fieldsOf(workspace);
    let index = [
      spaces.findIndex(({ uuid }) => uuid === was?.id),
      spaces.findIndex(({ uuid }) => uuid === workspace.id),
      spaces.findIndex(({ uuid, name }) => name === workspace.name && !reserved.has(uuid)),
    ].find((index) => index !== -1);
    if (index === undefined) {
      const theme = zenTheme({ colors: [], opacity: 0.5, texture: 0, textureType: "grain" });
      index = spaces.push({ uuid: workspace.id, name: workspace.name, containerTabId: 0, theme }) - 1;
    }
    const space = spaces[index];
    reserved.add(space.uuid);

    const { set, before }: Pick<Known, "set" | "before"> =
      was?.id === space.uuid ? was : { set: {}, before: {} };
    const isOurs = (name: string) =>
      Object.hasOwn(set, name) && isEqual(space[name as keyof Fields], set[name as keyof Fields]);
    const theirs = Object.keys(fields).filter((name) => !isOurs(name));
    const dropped = Object.keys(set).filter((name) => !Object.hasOwn(fields, name) && isOurs(name));
    const pick = (names: string[], from: Fields): Fields =>
      Object.fromEntries(names.map((name) => [name, from[name as keyof Fields]]));
    spaces[index] = { ...space, ...pick(dropped, before), ...fields };
    known[key] = {
      id: space.uuid,
      isNew: space.uuid === workspace.id,
      set: fields,
      before: { ...before, ...pick(theirs, space) },
    };
    if (workspace.position !== undefined) positions.set(space.uuid, workspace.position);
  }

  const removed = new Set<string>();
  for (const [key, { id, isNew, set }] of Object.entries(known)) {
    if (Object.hasOwn(workspaces, key)) continue;
    const space = spaces.find(({ uuid }) => uuid === id);
    const isAsSet = space && isEqual({ ...space, ...set }, space);
    const isLast = spaces.length === removed.size + 1;
    if (space && (!isNew || !isAsSet || isLast || isUsed(window, bookmarks, id))) continue;
    if (space) removed.add(id);
    delete known[key];
  }

  const positionOf = ({ uuid }: ZenWorkspace) => positions.get(uuid) ?? Number.POSITIVE_INFINITY;
  const list = spaces
    .filter(({ uuid }) => !removed.has(uuid))
    .sort((a, b) => (positionOf(a) === positionOf(b) ? 0 : positionOf(a) - positionOf(b)));

  Services.prefs.setStringPref(preference, JSON.stringify(known));
  if (isEqual(list, old)) return;
  await window.gZenWorkspaces.propagateWorkspaces(list);
  window.gZenWindowSync.propagateWorkspacesToAllWindows(list);
  for (const space of list)
    if (!isEqual(space.theme, old.find(({ uuid }) => uuid === space.uuid)?.theme))
      window.gZenThemePicker.onWorkspaceChange(space);
};
