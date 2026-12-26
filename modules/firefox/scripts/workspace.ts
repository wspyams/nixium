import { type Values, isObject, own } from "./merge";

type Workspace = { name: string; icon?: string; userContextId?: number };

export const changeWorkspaces = (store: unknown, workspaces: Map<string, Workspace>): Values => {
  if (!isObject(store)) throw new Error("is not a JSON object");
  const { data = [], order = [] } = store;
  if (!Array.isArray(data) || !Array.isArray(order) || !data.every(Array.isArray))
    throw new Error("has an unknown format");
  const known = new Map<unknown, unknown>(data.map(([id, workspace]) => [id, workspace]));
  for (const [id, workspace] of workspaces) {
    const before = known.get(id);
    known.set(id, {
      ...(isObject(before) ? before : { userContextId: 0, isSelected: null, isDefault: null }),
      ...workspace,
    });
  }
  const added = [...workspaces.keys()].filter((id) => !order.includes(id));
  const all = [...order, ...added];
  const first = own(store, "defaultID");
  return { ...store, defaultID: known.has(first) ? first : all[0], data: [...known], order: all };
};
