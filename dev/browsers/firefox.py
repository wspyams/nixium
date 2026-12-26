import contextlib
import json
import os
import shutil
import socket
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

LIMIT = 120
WEBSITE, OTHER = "http://localhost:8000", "http://127.0.0.1:8000"
profile, extension = Path("profile").absolute(), sys.argv[1]
messages = []

class Page(BaseHTTPRequestHandler):
    """An empty page, and what the extension sends"""

    def do_GET(self):
        self.send_response(200)
        self.send_header("Content-Type", "text/html")
        self.end_headers()

    def do_POST(self):
        messages.append(json.loads(self.rfile.read(int(self.headers["Content-Length"]))))
        self.do_GET()

    def log_message(self, *_):
        pass

@contextlib.contextmanager
def browser(program):
    """Runs the browser and gives a function for the commands of Marionette"""
    port = profile / "MarionetteActivePort"
    port.unlink(missing_ok=True)
    process = subprocess.Popen(
        [program, "--headless", "--marionette", "--profile", profile, "about:blank"],
        env=os.environ | {"MOZ_REMOTE_ALLOW_SYSTEM_ACCESS": "1"},
        stderr=open("browser.log", "a"),
    )
    try:
        end = time.monotonic() + LIMIT
        while not (port.exists() and port.read_text()):
            assert time.monotonic() < end and process.poll() is None, "The browser does not start"
            time.sleep(0.05)
        with socket.create_connection(("127.0.0.1", int(port.read_text())), LIMIT) as connection:
            stream = connection.makefile("rwb")

            def receive():
                size = b""
                while (digit := stream.read(1)) != b":":
                    assert digit, "the browser ended"
                    size += digit
                return json.loads(stream.read(int(size)))

            def call(command, **parameters):
                message = json.dumps([0, 1, command, parameters]).encode()
                stream.write(b"%d:%b" % (len(message), message))
                stream.flush()
                _, _, error, result = receive()
                assert not error, error
                return result

            receive()
            call("WebDriver:NewSession")
            yield call
            call("Marionette:Quit", flags=["eAttemptQuit"])
        assert process.wait(LIMIT) == 0, "The browser did not exit cleanly"
    finally:
        process.kill()
        process.wait()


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


def compare(step, actual, expected):
    if actual != expected:
        failures.append(f"{step}:\n  {actual}\ninstead of\n  {expected}")


threading.Thread(target=ThreadingHTTPServer(("", 8000), Page).serve_forever, daemon=True).start()
first, declared, removed = sys.argv[2:]
failures = []
profile.mkdir()
(profile / "user.js").write_text(
    # LibreWolf would delete the data of websites when it exits
    'user_pref("marionette.port", 0);\nuser_pref("privacy.sanitize.sanitizeOnShutdown", false);\n'
)

styles = profile / "chrome"
styles.mkdir()
(styles / "userContent.css").symlink_to("missing")  # of the user, so it stays

websites = {WEBSITE: {"theme": "first", "options": '{"declared":1}'}, OTHER: {}}
own = {"mine": "żółć", "options": '{"mine":{"b":1,"a":"żółć"},"declared":1}'}
values = {WEBSITE: own, OTHER: own | {"theme": "light", "half": "é\0\ud83d"}}
with browser(first) as call:
    compare("first", visit(call, values), websites)
    before = containers(call)
    compare("same names", {name: len(ids) for name, ids in before.items()}, {"Work": 1, "Vault": 2})
    compare("style", outline(call), "7px")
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
with browser(declared) as call:
    compare("set", visit(call), websites)
    compare("renamed", containers(call), {"Job": before["Work"], "Vault": before["Vault"]})
    compare("changed style", outline(call), "8px")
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
with browser(removed) as call:
    compare("removed", visit(call), websites)
    compare("not declared", containers(call), {"Job": before["Work"], "Vault": before["Vault"]})
    # A reset gives the IDs out again
    script = "service.resetDefault(); for (const _ of all) service.create('My mail', 'pet', 'blue')"
    privileged(call, script)
    mail = containers(call)["My mail"]
    compare("reused", sorted({*before["Vault"]} - {*mail}), [])

assert (styles / "userContent.css").is_symlink() and not (styles / "missing").exists()
(styles / "userChrome.css").write_text("#nav-bar { outline: 9px solid !important; }")
with browser(first) as call:
    after = containers(call)
    compare("after the reset", (after["My mail"], len(after["Vault"])), (mail, 2))
    compare("style of the user", outline(call), "9px")

shutil.rmtree(styles)
styles.write_text("")
with browser(first) as call:
    compare("a file in the way", containers(call), after)

if failures:
    sys.exit("\n".join(failures))
