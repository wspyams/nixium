import { own } from "./merge";

export type Declared<Settings> = { shared: Settings; profiles: Record<string, Settings> };

export const settingsOfProfile = <Settings>(profiles: Record<string, Settings>) => {
  const { currentProfile } = Cc["@mozilla.org/toolkit/profile-service;1"].getService(
    Ci.nsIToolkitProfileService,
  );
  return currentProfile ? own(profiles, currentProfile.name) : undefined;
};

const once = (topic: string, start: () => void) => {
  const observer = () => {
    Services.obs.removeObserver(observer, topic);
    start();
  };
  Services.obs.addObserver(observer, topic);
};
// The add-on manager is ready then, and no extension has started yet
export const onProfile = (start: () => void) => once("profile-after-change", start);
// All of `onProfile` is done then, and there is no window yet
export const beforeWindows = (start: () => void) => once("final-ui-startup", start);
