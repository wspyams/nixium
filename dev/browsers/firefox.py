import json
import shutil
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

from marionette import LIMIT, browser

WEBSITE, OTHER = "http://localhost:8000", "http://127.0.0.1:8000"
profile, extension = Path("profile").absolute(), sys.argv[1]
messages = []

CREATE_DATABASE = """
  new Promise((resolve, reject) => {
    const request = indexedDB.open("site", 1);
    request.onupgradeneeded = () =>
      request.result.createObjectStore("settings").put({ mine: "żółć" }, "user");
    request.onsuccess = () => resolve(request.result.close());
    request.onerror = () => reject(request.error);
  })
"""
READ_DATABASE = """
  new Promise((resolve, reject) => {
    const request = indexedDB.open("site");
    request.onerror = () => reject(request.error);
    request.onsuccess = () => {
      const records = {};
      const cursor = request.result.transaction("settings").objectStore("settings").openCursor();
      cursor.onsuccess = () => {
        if (!cursor.result) {
          request.result.close();
          return resolve(JSON.stringify(records));
        }
        records[cursor.result.key] = cursor.result.value;
        cursor.result.continue();
      };
    };
  })
"""
RECORDS = {"user": {"mine": "żółć"}, "theme": {"text": "日本", "list": [True, None, 1.5]}}

# What the rules for cookies say of these, and whether a cookie is still there after a start
RULES = {
    "http://a.example.org:8000": ("rule=1", "rule=1"),
    "http://b.example.org:8000": ("", None),
    "http://s.example.org:8000": ("rule=1", None),
    "http://127.0.0.2:8000": ("", None),
}

class Page(BaseHTTPRequestHandler):
    """An empty page, and what the extension sends"""

    first = {}  # the cookies of the first request, by website

    def do_GET(self):
        if self.command == "GET" and self.path == "/":
            self.first.setdefault(f"http://{self.headers['Host']}", self.headers["Cookie"])
        self.send_response(200)
        self.send_header("Content-Type", "text/html")
        self.end_headers()

    def do_POST(self):
        messages.append(json.loads(self.rfile.read(int(self.headers["Content-Length"]))))
        self.do_GET()

    def log_message(self, *_):
        pass


def compare_cookies(step, **expected):
    """Looks at what the browser sent first since the last time"""
    sent = Page.first.get(WEBSITE) or ""
    actual = dict(cookie.split("=", 1) for cookie in sent.split("; ") if cookie)
    compare(f"{step} cookies", (actual, Page.first.get(OTHER)), (expected, None))
    Page.first.clear()


def on_website(call, script):
    """The value of a promise on the website"""
    call("WebDriver:Navigate", url=WEBSITE)
    script = f"({script}).then(arguments[0], (error) => arguments[0](String(error)))"
    return call("WebDriver:ExecuteAsyncScript", script=script)["value"]


def visit(call, values=None):
    """Reads the websites, and then changes them"""
    result = {}
    for website in (WEBSITE, OTHER):
        call("WebDriver:Navigate", url=website)
        # As a text, because the answer could not have half a character
        entries = "return JSON.stringify(Object.fromEntries(Object.entries(localStorage)))"
        result[website] = json.loads(call("WebDriver:ExecuteScript", script=entries)["value"])
        if values:
            change = f"Object.assign(localStorage, {json.dumps(values[website])})"
            call("WebDriver:ExecuteScript", script=change)
    return result


def privileged(call, script):
    """Runs JavaScript in the browser itself, with its containers as `service`"""
    call("Marionette:SetContext", value="chrome")
    load = """
      const load = (path) => ChromeUtils.importESModule(path + "ContextualIdentityService.sys.mjs");
      let service;
      try {
        service = load("moz-src:///toolkit/components/contextualidentity/");
      } catch {
        service = load("resource://gre/modules/");
      }
      service = service.ContextualIdentityService;
      const all = service.getPublicIdentities().map(({ userContextId }) => userContextId);
      const containers = all.map((id) => [service.getUserContextLabel(id), id]);
    """
    result = call("WebDriver:ExecuteScript", script=load + script)["value"]
    call("Marionette:SetContext", value="content")
    return result


def reports(call):
    """What nixium could not do"""
    script = """
      const messages = Services.console.getMessageArray();
      return messages.filter((message) => message instanceof Ci.nsIScriptError)
        .map(({ errorMessage }) => errorMessage);
    """
    return [text for text in privileged(call, script) if text.startswith("nixium: ")]


def containers(call):
    """The containers by their name, without those that the browser starts with"""
    names = {}
    for name, number in privileged(call, "return containers"):
        if name in ("Work", "Job", "Vault", "My mail"):
            names.setdefault(name, []).append(number)
    return names


def outline(call):
    bar = "window.document.getElementById('nav-bar')"
    return privileged(call, f"return window.getComputedStyle({bar}).outlineWidth")


def features(call):
    """The panels in the sidebar of Floorp, and settings that it keeps as JSON"""
    script = """
      const { prefs } = Services;
      const settings = (name) => JSON.parse(prefs.getStringPref(name, "{}"));
      const panels = window.document.querySelectorAll(".panel-sidebar-panel[data-panel-id]");
      const gestures = settings("floorp.mousegesture.config");
      return {
        panels: Array.from(panels, (panel) => panel.dataset.panelId),
        shortcuts: Object.keys(settings("floorp.keyboardshortcut.config").shortcuts).sort(),
        trail: [gestures.trailWidth, gestures.trailColor],
        enabled: ["mousegesture", "browser.ssb"].map((name) =>
          prefs.getBoolPref(`floorp.${name}.enabled`, false)),
        unloading: settings("floorp.tabs.autoUnload").minInactiveMinutes,
        workspaces: settings("floorp.workspaces.v4.store").data.map(([, { name, userContextId }]) =>
          [name, userContextId]),
        backup: [settings("nixium.backup.floorp.mousegesture.config").trailWidth,
          settings("nixium.backup.floorp.tabs.autoUnload").minInactiveMinutes],
      };
    """
    end = time.monotonic() + LIMIT
    while not (found := privileged(call, script))["panels"]:
        assert time.monotonic() < end, "the sidebar has no panels"
        time.sleep(0.05)
    return found


def compare(step, actual, expected):
    if actual != expected:
        failures.append(f"{step}:\n  {actual}\ninstead of\n  {expected}")


threading.Thread(target=ThreadingHTTPServer(("", 8000), Page).serve_forever, daemon=True).start()
first, declared, removed, *others = sys.argv[2:]
is_floorp = others == ["floorp"]
failures = []
profile.mkdir()
(profile / "user.js").write_text(
    # LibreWolf would delete the data of websites when it exits
    'user_pref("marionette.port", 0);\nuser_pref("privacy.sanitize.sanitizeOnShutdown", false);\n'
    'user_pref("network.dns.localDomains", "a.example.org,b.example.org,s.example.org");\n'
    # Zen opens the last session again, with its cookies
    'user_pref("browser.sessionstore.privacy_level", 2);\n'
)

styles = profile / "chrome"
styles.mkdir()
(styles / "userContent.css").symlink_to("missing")  # of the user, so it stays

websites = {WEBSITE: {"theme": "first", "options": '{"declared":1}'}, OTHER: {}}
own = {"mine": "żółć", "options": '{"mine":{"b":1,"a":"żółć"},"declared":1}'}
values = {WEBSITE: own, OTHER: own | {"theme": "light", "half": "é\0\ud83d"}}
with browser(first, profile) as call:
    compare("first", visit(call, values), websites)
    compare_cookies("first", login="made-up", theme="light", taken="from here")
    script = """
      for (const text of ["mine=1", "theme=mine"]) document.cookie = `${text}; max-age=9999`;
      document.cookie = "taken=; max-age=0";
    """
    call("WebDriver:Navigate", url=WEBSITE)
    call("WebDriver:ExecuteScript", script=script)
    kept = {}
    for website in RULES:
        call("WebDriver:Navigate", url=website)
        script = "document.cookie = 'rule=1; max-age=9999'; return document.cookie"
        kept[website] = call("WebDriver:ExecuteScript", script=script)["value"]
    compare("rules", kept, {website: rule[0] for website, rule in RULES.items()})
    compare("database", on_website(call, CREATE_DATABASE), None)
    Page.first.clear()
    before = containers(call)
    compare("same names", {name: len(ids) for name, ids in before.items()}, {"Work": 1, "Vault": 2})
    compare("style", outline(call), "7px")
    # An older version does not start with their profiles
    if (name := Path(first).name) in ("firefox-beta", "firefox-nightly"):
        script = "return Services.dirsvc.get('UAppData', Ci.nsIFile).leafName"
        compare("profiles", privileged(call, script), name)
    if is_floorp:
        shortcuts = ["floorp-toggle-command-palette", "floorp-toggle-zen-mode"]
        set_first = {
            "panels": ["first"],
            "shortcuts": [*shortcuts, "reload"],
            "trail": [7, "#37ff00"],
            "enabled": [False, False],
            "unloading": 20,
            "backup": [None, None],
            "workspaces": [["Vault", before["Vault"][1]]],
        }
        compare("features", features(call), set_first)
        change = """
          const change = (name, values) => Services.prefs.setStringPref(name, JSON.stringify({
            ...JSON.parse(Services.prefs.getStringPref(name)), ...values }));
          change("floorp.mousegesture.config", { trailColor: "#000000", trailWidth: 3 });
          change("floorp.tabs.autoUnload", { minInactiveMinutes: 30 });
        """
        privileged(call, change)
    vault = before["Vault"][0]
    privileged(call, f"service.update({vault}, 'Mine', 'pet', 'blue')")

websites = {
    WEBSITE: {
        "mine": "żółć",
        "options": '{"mine":{"b":1,"a":"żółć"},"declared":2,"list":[true,null,1.5]}',
        "theme": "日本",
    },
    OTHER: values[OTHER],
}
with browser(declared, profile) as call:
    compare("set", visit(call), websites)
    compare_cookies("set", login="made-up", theme="dark", taken="from here", mine="1")
    missing = f"nixium: could not change the data of websites: {WEBSITE}: missing: there is no such database"
    compare("reports", reports(call), [missing])
    for website in RULES:
        call("WebDriver:Navigate", url=website)
    sent = {website: Page.first.get(website) for website in RULES}
    compare("rules", sent, {website: rule[1] for website, rule in RULES.items()})
    compare("set records", json.loads(on_website(call, READ_DATABASE)), RECORDS)
    names = on_website(call, "indexedDB.databases().then((all) => all.map(({ name }) => name))")
    compare("no other database", names, ["site"])
    call("WebDriver:Navigate", url=WEBSITE)
    call("WebDriver:ExecuteScript", script="document.cookie = 'theme=mine; max-age=9999'")
    Page.first.clear()
    compare("renamed", containers(call), {"Job": before["Work"], "Vault": before["Vault"]})
    compare("changed style", outline(call), "8px")
    if is_floorp:
        set_later = {
            "panels": ["declared"],
            "shortcuts": shortcuts,
            "trail": [8, "#000000"],
            "enabled": [True, True],
            "unloading": 30,
            "backup": [3, None],
            "workspaces": [["Safe", before["Vault"][1]]],
        }
        compare("changed features", features(call), set_later)
    # Only for this start, because it is not signed
    call("Addon:Install", path=extension, temporary=True)
    end = time.monotonic() + LIMIT
    while not messages:
        assert time.monotonic() < end, "the extension does not start"
        time.sleep(0.05)
    storage = {"options": {"declared": 2}, "new": {"text": "日本", "list": [True, None, 1.5]}}
    # The pipe has no secret
    local = storage | {"token": "made-up"}
    compare("extension", messages, [{"local": local, "sync": storage}])

websites[WEBSITE] = {"mine": "żółć", "options": '{"mine":{"b":1,"a":"żółć"}}'}
with browser(removed, profile) as call:
    compare("removed", visit(call), websites)
    compare_cookies("removed", theme="mine", mine="1")
    records = json.loads(on_website(call, READ_DATABASE))
    compare("reports", reports(call), [])
    compare("removed records", records, {"user": RECORDS["user"]})
    compare("not declared", containers(call), {"Job": before["Work"], "Vault": before["Vault"]})
    if is_floorp:
        found = features(call)
        compare("default panels", [name[:14] for name in found.pop("panels")], ["default-panel-"] * 6)
        del set_later["panels"]
        expected = set_later | {"trail": [6, "#000000"], "enabled": [False, True]}
        compare("features not declared", found, expected)
    # A reset gives the IDs out again
    script = "service.resetDefault(); for (const _ of all) service.create('My mail', 'pet', 'blue')"
    privileged(call, script)
    mail = containers(call)["My mail"]
    compare("reused", sorted({*before["Vault"]} - {*mail}), [])

assert (styles / "userContent.css").is_symlink() and not (styles / "missing").exists()
(styles / "userChrome.css").write_text("#nav-bar { outline: 9px solid !important; }")
with browser(first, profile) as call:
    after = containers(call)
    compare("after the reset", (after["My mail"], len(after["Vault"])), (mail, 2))
    compare("style of the user", outline(call), "9px")

shutil.rmtree(styles)
styles.write_text("")
with browser(first, profile) as call:
    compare("a file in the way", containers(call), after)

if failures:
    sys.exit("\n".join(failures))
