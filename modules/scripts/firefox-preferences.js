// `shared` and `profiles` come before this file, whose names are only visible in it.
const declare = (preferences) => {
  for (const [name, value] of Object.entries(preferences)) {
    // As a default, a preference leaves nothing in the profile when it is no longer declared.
    clearPref(name);
    // `defaultPref` would not change one that LibreWolf locks.
    lockPref(name, value);
    unlockPref(name);
  }
};
declare(shared);

if (Object.keys(profiles).length > 0) {
  const { currentProfile } = Components.classes["@mozilla.org/toolkit/profile-service;1"].getService(
    Components.interfaces.nsIToolkitProfileService,
  );
  if (currentProfile) declare(profiles[currentProfile.name] ?? {});
}
