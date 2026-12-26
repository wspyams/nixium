// `declared` comes before this file. Its names are only visible in it.
const load = () => {
  const name = "ContextualIdentityService.sys.mjs";
  try {
    return ChromeUtils.importESModule(`moz-src:///toolkit/components/contextualidentity/${name}`);
  } catch {
    // Where Firefox ESR 153 has it
    return ChromeUtils.importESModule(`resource://gre/modules/${name}`);
  }
};

const start = () => {
  const { ContextualIdentityService: service } = load();
  const { currentProfile } = Cc["@mozilla.org/toolkit/profile-service;1"].getService(
    Ci.nsIToolkitProfileService,
  );
  const containers = declared.profiles[currentProfile?.name] ?? declared.shared;

  // The ID of each container that was ever declared, because the data belongs to it. A reset gives
  // the IDs out again, so one only counts together with its name. The browser saves names and
  // preferences at different times, so a new name counts next to the old one until it exits.
  const preference = "nixium.containers";
  const read = () => {
    try {
      return Object.entries(JSON.parse(Services.prefs.getStringPref(preference, "{}")));
    } catch {
      return [];
    }
  };
  const known = new Map(read());
  const save = () =>
    Services.prefs.setStringPref(preference, JSON.stringify(Object.fromEntries(known)));

  const find = (test) =>
    service
      .getPublicIdentities()
      .map(({ userContextId }) => [userContextId, service.getUserContextLabel(userContextId)])
      .find(([id, label]) => test(id, label))?.[0];
  const isKnown = (id, label) => [...known.values()].some(([i, ...names]) => i === id && names.includes(label));

  for (const [key, { name, icon, color }] of Object.entries(containers)) {
    try {
      const [knownId, ...names] = known.get(key) ?? [];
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

  // Another name that you give to a container does not make it another one.
  Services.obs.addObserver(({ wrappedJSObject: { userContextId, name } }) => {
    for (const [key, [id, last]] of known) if (id === userContextId) known.set(key, [id, name, last]);
    save();
  }, "contextual-identity-updated");
  // After a reset, this one has the ID of another.
  Services.obs.addObserver(({ wrappedJSObject: { userContextId } }) => {
    for (const [key, [id]] of known) if (id === userContextId) known.delete(key);
    save();
  }, "contextual-identity-created");
  Services.obs.addObserver(() => {
    for (const [key, [id, name]] of known) known.set(key, [id, name]);
    save();
  }, "quit-application-granted");
};

const topic = "profile-after-change";
const observer = () => {
  Services.obs.removeObserver(observer, topic);
  start();
};
Services.obs.addObserver(observer, topic);
