import { type Values, isEqual } from "./merge";

export type Note = Values & { value: string };

// Says what to do with a cookie, and what can be there from here. `stored` is the hash of its value.
// The browser writes cookies to the disk only later, so the notes from before stay until a start
// finds the new cookie
export const changeCookie = (
  stored: string | undefined,
  known: Note[],
  declared: Note | undefined,
): { change?: "set" | "remove"; notes: Note[] } => {
  const isOurs = known.some(({ value }) => value === stored);
  if (!declared) return isOurs ? { change: "remove", notes: known } : { notes: [] };

  const notes = [...known.filter((note) => !isEqual(note, declared)), declared];
  if (stored === undefined) return { change: "set", notes };
  if (known.length === 0) throw new Error("exists already, and not from here");
  if (!isEqual(known.at(-1), declared)) return { change: "set", notes };
  // The last change did not reach the disk, or only the browser knows whether all of it did
  if (known.length > 1 && isOurs)
    return { change: "set", notes: stored === declared.value ? [declared] : notes };
  return { notes: [declared] };
};

export const isCookieValue = (text: string) => /^[!-:<-~]([ -:<-~]*[!-:<-~])?$/.test(text);
