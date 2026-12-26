import { type Declared, settingsOfProfile } from "./profile";

type Preferences = Record<string, Preference>;
declare const declared: Declared<Preferences>;

const declare = (preferences: Preferences) => {
  for (const [name, value] of Object.entries(preferences)) {
    // As a default, a preference leaves nothing in the profile when it is no longer declared
    clearPref(name);
    // `defaultPref` would not change one that LibreWolf locks
    lockPref(name, value);
    unlockPref(name);
  }
};
declare(declared.shared);
// Without any, the sandbox of autoconfig is on, which hides the profile
if (Object.keys(declared.profiles).length > 0) declare(settingsOfProfile(declared.profiles) ?? {});
