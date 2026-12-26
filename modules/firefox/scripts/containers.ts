import { type Declared, onProfile, settingsOfProfile } from "./profile";

type Known = [id: number, ...names: string[]];
declare const declared: Declared<Record<string, { name: string; icon: string; color: string }>>;

const load = () => {
  const name = "ContextualIdentityService.sys.mjs";
  try {
    return ChromeUtils.importESModule(`moz-src:///toolkit/components/contextualidentity/${name}`);
  } catch {
    // Where Firefox ESR 153 has it
    return ChromeUtils.importESModule(`resource://gre/modules/${name}`);
  }
};

onProfile(() => {
  const { ContextualIdentityService: service } = load();
  const containers = settingsOfProfile(declared.profiles) ?? declared.shared;

  // The ID of each container that was ever declared, because the data belongs to it. A reset gives
  // the IDs out again, so one only counts together with its name. The browser saves names and
  // preferences at different times, so a new name counts next to the old one until it exits
  const preference = "nixium.containers";
  const read = (): [string, Known][] => {
    try {
      return Object.entries(JSON.parse(Services.prefs.getStringPref(preference, "{}")));
    } catch {
      return [];
    }
  };
  const known = new Map(read());
  const save = () =>
    Services.prefs.setStringPref(preference, JSON.stringify(Object.fromEntries(known)));

  const find = (test: (id: number, label: string) => boolean) =>
    service
      .getPublicIdentities()
      .map(({ userContextId }) => userContextId)
      .find((id) => test(id, service.getUserContextLabel(id)));
  const isKnown = (id: number, label: string) =>
    [...known.values()].some(([i, ...names]) => i === id && names.includes(label));

  for (const [key, { name, icon, color }] of Object.entries(containers)) {
    try {
      const [knownId, ...names]: [id?: number, ...names: string[]] = known.get(key) ?? [];
      const id =
        find((id, label) => id === knownId && names.includes(label)) ??
        find((id, label) => label === name && !isKnown(id, label)) ??
        service.create(name, icon, color).userContextId;
      known.set(key, [id, name, service.getUserContextLabel(id)]);
      service.update(id, name, icon, color);
    } catch (error) {
      Cu.reportError(`nixium: could not set the container ${key}: ${error}`);
    }
  }
  save();

  // Another name that you give to a container does not make it another one
  Services.obs.addObserver(({ wrappedJSObject: { userContextId, name } }) => {
    for (const [key, [id, last]] of known)
      if (id === userContextId) known.set(key, [id, name, last]);
    save();
  }, "contextual-identity-updated");
  // After a reset, this one has the ID of another
  Services.obs.addObserver(({ wrappedJSObject: { userContextId } }) => {
    for (const [key, [id]] of known) if (id === userContextId) known.delete(key);
    save();
  }, "contextual-identity-created");
  Services.obs.addObserver(() => {
    for (const [key, [id, name]] of known) known.set(key, [id, name]);
    save();
  }, "quit-application-granted");
});
