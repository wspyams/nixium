import contextlib
import json
import os
import re
import socket
import subprocess
import sys
import time
import zipfile
from pathlib import Path

LIMIT = 60
SETTLE = 5  # seconds for an extension to start or show a page, which nothing announces

STARTED = """
const [id, done] = arguments;
done(Boolean(WebExtensionPolicy.getByID(id)?.extension?.uuid));
"""
DESCRIBE = """
const [id, done] = arguments;
(async () => {
  const load = (name) => ChromeUtils.importESModule(`resource://gre/modules/${name}.sys.mjs`)[name];
  const { extension, mozExtensionHostname } = WebExtensionPolicy.getByID(id);
  const { manifest } = extension;
  const origin = `moz-extension://${mozExtensionHostname}/`;
  const database = await load("ExtensionStorageIDB").open(
    load("ExtensionStorageIDB").getStoragePrincipal(extension),
    extension.hasPermission("unlimitedStorage"),
  );
  const { extensionStorageSync } = ChromeUtils.importESModule(
    "resource://gre/modules/ExtensionStorageSync.sys.mjs",
  );
  const pages = [
    manifest.options_ui?.page,
    (manifest.browser_action ?? manifest.action)?.default_popup,
    manifest.sidebar_action?.default_panel,
  ];
  const errors = Services.console
    .getMessageArray()
    .filter((message) => message instanceof Ci.nsIScriptError)
    .filter(({ flags, sourceName }) => !(flags & 1) && sourceName.startsWith(origin))
    .map(({ errorMessage, sourceName }) => `${sourceName.slice(origin.length)}: ${errorMessage}`);
  // What it wrote with `console.error`
  const logged = Cc["@mozilla.org/consoleAPI-storage;1"]
    .getService(Ci.nsIConsoleAPIStorage)
    .getEvents()
    .filter(({ level, filename }) => level === "error" && filename.startsWith(origin))
    .map((event) => {
      const words = event.arguments.map((word) => String(word?.message ?? word));
      return `${event.filename.slice(origin.length)}: ${words.join(" ")}`;
    });
  return {
    errors: [...errors, ...logged],
    pages: pages.filter(Boolean).map((page) => new URL(page, origin).href),
    storage: { local: await database.get(null), sync: await extensionStorageSync.get(extension, null) },
  };
})().then((result) => done(JSON.stringify(result)), (error) => done(JSON.stringify({ error: `${error}` })));
"""

CONTROLS = """
const controls = {};
const visit = (root) => {
  for (const element of root.querySelectorAll("*")) {
    if (element.shadowRoot) visit(element.shadowRoot);
    const { checked, id, name, tagName, type, value } = element;
    const state = element.getAttribute("aria-checked") ?? element.getAttribute("aria-pressed");
    const isControl = ["INPUT", "SELECT", "TEXTAREA"].includes(tagName);
    if (!isControl && state === null) continue;
    const key = `${id} ${name ?? ""} ${type === "radio" ? value : ""}`;
    const position = Object.keys(controls).filter((other) => other.startsWith(`${key} #`)).length;
    controls[`${key} #${position}`] =
      !isControl ? state === "true" : ["checkbox", "radio"].includes(type) ? checked : value;
  }
};
visit(document);
const outer = document.querySelectorAll("html, body, body > *, body > * > *");
return {
  controls,
  attributes: Array.from(outer).flatMap((element) =>
    Array.from(element.attributes, ({ name, value }) => `${name}=${value}`),
  ),
  text: document.body.innerText.split(String.fromCharCode(10)),
};
"""

@contextlib.contextmanager
def browser(program, profile):
    """Runs Firefox and gives a function that sends a command to it"""
    profile.mkdir()
    # Port 0 would be better, but then Firefox writes the number into a file only at the end
    with socket.create_server(("127.0.0.1", 0)) as free:
        port = free.getsockname()[1]
    (profile / "user.js").write_text(f'user_pref("marionette.port", {port});\n')
    process = subprocess.Popen(
        [program, "--headless", "--marionette", "--no-remote", "--profile", profile],
        # Without it, Marionette only sees pages
        env=os.environ | {"MOZ_REMOTE_ALLOW_SYSTEM_ACCESS": "1"},
        stdout=open(profile / "log", "w"),
        stderr=subprocess.STDOUT,
    )
    try:
        end = time.monotonic() + LIMIT
        while True:
            try:
                connection = socket.create_connection(("127.0.0.1", port), LIMIT)
                break
            except OSError:
                if time.monotonic() > end or process.poll() is not None:
                    sys.exit((profile / "log").read_text()[-2000:])
                time.sleep(0.1)
        stream = connection.makefile("rb")

        def receive():
            size = b""
            while (character := stream.read(1)) != b":":
                size += character
            return json.loads(stream.read(int(size)))

        receive()
        last = 0

        def call(method, **parameters):
            nonlocal last
            last += 1
            message = json.dumps([0, last, method, parameters]).encode()
            connection.sendall(b"%d:%s" % (len(message), message))
            _, _, error, result = receive()
            if error:
                raise RuntimeError(f"{method}: {error['message']}")
            return result.get("value") if isinstance(result, dict) else result

        call("WebDriver:NewSession")
        yield call
        call("Marionette:Quit", flags=["eForceQuit"])
        process.wait(LIMIT)
    finally:
        process.kill()
        process.wait()


def look(program, profile):
    with browser(program, profile) as call:

        def privileged(script):
            call("Marionette:SetContext", value="chrome")
            result = call("WebDriver:ExecuteAsyncScript", script=script, args=[identifier])
            call("Marionette:SetContext", value="content")
            return result

        end = time.monotonic() + LIMIT
        while not privileged(STARTED):
            assert time.monotonic() < end, "the extension does not start"
            time.sleep(0.2)
        time.sleep(SETTLE)
        # Before a page can change anything
        found = json.loads(privileged(DESCRIBE))
        found["shown"] = {}
        for number, page in enumerate(found.pop("pages")):
            try:
                call("WebDriver:Navigate", url=page)
                time.sleep(SETTLE)
                found["shown"][number] = call("WebDriver:ExecuteScript", script=CONTROLS, args=[])
            except RuntimeError as error:
                # A popup can close itself
                print(f"{page}: {error}", file=sys.stderr)
        after = json.loads(privileged(DESCRIBE))
        found["errors"] = after["errors"]
        found["storage after its pages"] = after["storage"]
        return found


def differences(before, after, path=()):
    """What `after` has that `before` does not"""
    if isinstance(after, dict):
        before = before if isinstance(before, dict) else {}
        for key, value in after.items():
            yield from differences(before.get(key), value, (*path, key))
    elif isinstance(after, list) and isinstance(before, list) and path[-1:] in {("attributes",), ("text",)}:
        yield from ((path, value) for value in after if value not in before)
    elif before != after:
        yield path, after


def lost(declared, stored, path=()):
    """What was declared and is no longer stored"""
    if isinstance(declared, dict):
        for key, value in declared.items():
            stored_here = stored.get(key) if isinstance(stored, dict) else None
            yield from lost(value, stored_here, (*path, key))
    elif stored != declared:
        yield ".".join(path)


def leaves(value):
    if isinstance(value, dict):
        value = list(value.values())
    return [leaf for inner in value for leaf in leaves(inner)] if isinstance(value, list) else [value]


def at(value, path):
    for key in path:
        value = value.get(key, {})
    return value


def source(package):
    """The code of the extension"""
    with zipfile.ZipFile(package) as files:
        return "\n".join(
            files.read(name).decode(errors="replace")
            for name in files.namelist()
            if name.endswith((".html", ".js", ".mjs"))
        )


case = json.loads(Path(sys.argv[1]).read_text())
identifier = case["id"]


def compare(without, used, start):
    """What shows that the settings are used, and what is wrong"""
    settings, wanted = start["settings"], leaves(start["settings"])

    def is_wanted(value):
        """Whether a declared value is there, which can be a part of a text"""
        if isinstance(value, bool):
            return value in wanted
        words = re.split(r"[^\w.:/-]+", str(value).lower())
        return any(str(want).lower() in words for want in wanted if not isinstance(want, bool))

    problems = [
        f"error in {error}"
        for error in used["errors"]
        if error not in without["errors"] and not any(known in error for known in case["errors"])
    ]
    for storage in ("storage", "storage after its pages"):
        problems += [
            f"{name} was changed in the {storage}" for name in lost(start["declared"], used[storage])
        ]

    shown = [
        [" ".join(path[2:]), value]
        for path, value in differences(without["shown"], used["shown"])
        if isinstance(value, bool) or is_wanted(value)
    ]
    if case["storage"] == "managed":
        changes = differences(without["storage"], used["storage"])
        filled = [".".join(path) for path, value in changes if is_wanted(value)]
    else:
        before, after = (
            at(found["storage"][case["storage"]], case["path"]) for found in (without, used)
        )
        filled = [name for name in case["names"] if name in after and name not in settings]
        problems += [
            f"{name} is {after[name]} instead of {before[name]}"
            for name in filled
            if name in before and before[name] != after[name]
        ]
    return shown, filled, problems

code = source(case["xpi"])
problems = [
    f"nothing reads {name}"
    for name in case["names"]
    if name not in case["indirect"]
    and len(re.findall(rf"(?<![\w-]){re.escape(name)}(?![\w-])", code)) < 2
]
without = look(case["plain"], Path("without"))
shown, filled = [], []
for number, start in enumerate(case["starts"]):
    used = look(start["program"], Path(f"with-{number}"))
    results = compare(without, used, start)
    shown += results[0]
    filled += results[1]
    problems += results[2]
if not shown and not filled and not case["hidden"]:
    problems.append("nothing shows that it uses the settings")

result = {"tested": len(case["names"]), "shown": shown[:10], "filled": filled[:10], "problems": problems}
print(json.dumps(result, ensure_ascii=False, indent=2))
sys.exit(bool(problems))
