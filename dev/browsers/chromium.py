import contextlib
import json
import os
import select
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

LIMIT = 120
WEBSITE, OTHER = "http://localhost:8000", "http://127.0.0.1:8000"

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
    logins = {}  # what the browser sent, by path
    first = {}  # the cookies of the first request, by website

    def do_GET(self):
        self.send_response(200)
        if self.path.startswith("/login"):
            self.logins[self.path] = self.headers["Cookie"]
            self.send_header("Set-Cookie", f"login={self.path}; Max-Age=9999")
        elif self.path == "/":
            self.first.setdefault(f"http://{self.headers['Host']}", self.headers["Cookie"])
        self.send_header("Content-Type", "text/html")
        self.end_headers()

    def log_message(self, *_):
        pass


@contextlib.contextmanager
def browser(program, directory, extension, identifier, *arguments):
    """Runs the browser and gives a function for JavaScript in the extension or on a website"""
    commands, answers = os.pipe(), os.pipe()
    # The browser expects its DevTools pipe at the descriptors 3 and 4
    process = subprocess.Popen(
        ["sh", "-c", f'exec "$@" 3<&{commands[0]} 4>&{answers[1]}', "sh", program]
        + ["--headless=new", f"--user-data-dir={directory}", "--no-first-run"]
        + ["--no-sandbox", "--disable-gpu", "--password-store=basic"]
        + ["--host-resolver-rules=MAP *.example.org 127.0.0.1"]
        + ["--remote-debugging-pipe", "--enable-unsafe-extension-debugging", *arguments],
        pass_fds=(commands[0], answers[1]),
        env=os.environ | {"XDG_CONFIG_HOME": os.environ["HOME"]},
        stderr=open("browser.log", "a"),
    )
    os.close(commands[0])
    os.close(answers[1])
    messages, last = b"", 0

    def call(method, session=None, limit=LIMIT, **params):
        nonlocal messages, last
        last += 1
        message = {"id": last, "method": method, "params": params}
        if session:
            message["sessionId"] = session
        os.write(commands[1], json.dumps(message).encode() + b"\0")
        end = time.monotonic() + limit
        while True:
            while b"\0" in messages:
                message, messages = messages.split(b"\0", 1)
                answer = json.loads(message)
                if answer.get("id") == last:
                    if "error" in answer:
                        raise RuntimeError(f"{method}: {answer['error']['message']}")
                    return answer["result"]
            if not select.select([answers[0]], [], [], max(0, end - time.monotonic()))[0]:
                raise RuntimeError(f"{method}: no answer")
            part = os.read(answers[0], 1 << 16)
            if not part:
                sys.exit(f"{method}: the browser ended")
            messages += part

    def wait_for(find, failure):
        end = time.monotonic() + LIMIT
        while not (result := find()):
            assert time.monotonic() < end, failure
            time.sleep(0.05)
        return result

    def attach(matches):
        for target in filter(matches, call("Target.getTargets")["targetInfos"]):
            target_id = target["targetId"]
            return call("Target.attachToTarget", targetId=target_id, flatten=True)["sessionId"]

    def evaluate_on(website, expression):
        # In the first tab, because Vivaldi does not load others before it shows them. It also
        # replaces that one while it starts, and then nothing answers
        def attempt():
            page = attach(lambda target: target["type"] == "page" and target["url"])
            if page:
                with contextlib.suppress(RuntimeError):
                    call("Page.navigate", page, 5, url=website)
                    if evaluate("origin", page, 5) == website:
                        return [evaluate(expression, page, 5)]

        return wait_for(attempt, "the website does not load")[0]

    def evaluate(expression, session=None, limit=LIMIT):
        result = call(
            "Runtime.evaluate",
            session or worker,
            limit,
            expression=expression,
            awaitPromise=True,
            returnByValue=True,
        )
        if "exceptionDetails" in result:
            sys.exit(f"{expression}: {result['result'].get('description')}")
        return result["result"].get("value")

    try:
        loaded = call("Extensions.loadUnpacked", path=extension)["id"]
        assert loaded == identifier, loaded
        script = f"chrome-extension://{identifier}/storage.js"
        worker = wait_for(
            lambda: attach(lambda target: target["url"] == script), "the extension does not start"
        )
        wait_for(lambda: evaluate("typeof count === 'function'"), "the extension does not start")
        yield lambda expression, website=None: (
            evaluate_on(website, expression) if website else evaluate(expression)
        )
        call("Browser.close")
        assert process.wait(LIMIT) == 0, "the browser did not exit cleanly"
    finally:
        process.kill()
        process.wait()


def compare(name, step, actual, expected):
    for area, values in expected.items():
        if actual[area] != values:
            failures.append(f"{name}, {area}, {step}:\n  {actual[area]}\ninstead of\n  {values}")


def test_containers(apply):
    """Declares a container of the user, with another name"""
    file = Path(directory, "Default", "Preferences")
    preferences = json.loads(file.read_text())
    own = {"icon": 5, "background_color": -1}
    containers = preferences.setdefault(name, {}).setdefault("containers", {})
    containers["enabled"] = True
    containers["list"] = [{"id": "own", "name": "Job", "later": 1, **own}, {"id": "other", "name": "Other", **own}]
    file.write_text(json.dumps(preferences))

    def login(container):
        path = f"/login-{len(Page.logins)}"
        with browser(*run, f"--container={container}", WEBSITE + path):
            end = time.monotonic() + LIMIT
            while path not in Page.logins:
                assert time.monotonic() < end, "the container does not open"
                time.sleep(0.05)
        return path, Page.logins[path]

    first, _ = login("Job")
    subprocess.run([apply], check=True)
    entries = json.loads(file.read_text())[name]["containers"]["list"]
    if [entry["name"] for entry in entries] != ["Job", "Other", "Vault", "Vault"]:
        failures.append(f"{name}, containers: {entries}")
    if entries[0].get("later") != 1:
        failures.append(f"{name}, containers: lost a part of {entries[0]}")
    subprocess.run([apply], check=True)
    _, cookie = login("Job")
    if cookie != f"login={first}":
        failures.append(f"{name}, containers: sent {cookie} instead of the login of {first}")


def compare_cookies(step, **expected):
    """Looks at what the browser sent first since the last time"""
    sent = Page.first.get(WEBSITE) or ""
    actual = dict(cookie.split("=", 1) for cookie in sent.split("; ") if cookie)
    if actual != expected:
        failures.append(f"{name}, cookies, {step}: {actual} instead of {expected}")
    if Page.first.get(OTHER):
        failures.append(f"{name}, cookies, {step}: also sent {Page.first[OTHER]} to {OTHER}")
    Page.first.clear()


def read_websites(evaluate):
    # As a text, because the answer could not have half a character
    entries = "JSON.stringify(Object.fromEntries(Object.entries(localStorage)))"
    return {website: json.loads(evaluate(entries, website)) for website in (WEBSITE, OTHER)}


threading.Thread(target=ThreadingHTTPServer(("", 8000), Page).serve_forever, daemon=True).start()
name, program, directory, extension, identifier, first, declared, removed, *containers = sys.argv[1:]
run = (program, directory, extension, identifier)
failures = []

subprocess.run([first], check=True)
with browser(*run) as evaluate:
    evaluate("create()")
    before = evaluate("read()")
    websites = {WEBSITE: {"theme": "first", "options": '{"declared":1}'}, OTHER: {}}
    compare(name, "first", read_websites(evaluate), websites)
    compare_cookies("first")
    evaluate("void ['mine=1', 'taken=mine'].map((text) => (document.cookie = `${text}; max-age=9999`))", WEBSITE)
    evaluate(CREATE_DATABASE, WEBSITE)
    kept = {website: evaluate("document.cookie = 'rule=1; max-age=9999'; document.cookie", website) for website in RULES}
    compare(name, "first", {"rules": kept}, {"rules": {website: rule[0] for website, rule in RULES.items()}})
    if name == "ungoogled-chromium":
        packages = Path(directory, "External Extensions", "external_extensions.json")
        for declared_id in json.loads(packages.read_text()):
            installed = Path(directory, "Default", "Extensions", declared_id)
            end = time.monotonic() + LIMIT
            while not any(installed.glob("*")):
                assert time.monotonic() < end, f"{declared_id} is not installed"
                time.sleep(0.05)
    own = {"mine": "żółć", "options": '{"mine":{"b":1,"a":"żółć"},"declared":1}'}
    websites[WEBSITE] |= own
    websites[OTHER] = own | {"theme": "light", "half \ud83d": "é\0\ud83d", "large": "x" * 1000000}

is_stored = False
while not is_stored:
    with browser(*run) as evaluate:
        is_stored = read_websites(evaluate) == websites
        if not is_stored:
            for website, values in websites.items():
                evaluate(f"void Object.assign(localStorage, {json.dumps(values)})", website)

Page.first.clear()
subprocess.run([declared], check=True)
expected = json.loads(json.dumps(before))
for area in "local", "sync":
    expected[area]["options"]["declared"] = 2
    expected[area]["new"] = {"text": "日本", "list": [True, None, 1.5]}
record = {"text": "日本", "list": [True, None, 1.5, -7], "long": "100000 characters"}
expected["indexedDB"]["counted"].insert(0, [-1, record | {"id": -1}])
expected["indexedDB"]["named"].insert(1, ["new", record])
websites[WEBSITE]["theme"] = "日本"
websites[WEBSITE]["options"] = '{"mine":{"b":1,"a":"żółć"},"declared":2,"list":[true,null,1.5]}'
with browser(*run) as evaluate:
    compare(name, "set", evaluate("read()"), expected)
    compare(name, "set", read_websites(evaluate), websites)
    from_here = {} if name == "microsoft-edge" else {"login": "made-up", "theme": "dark"}
    compare_cookies("set", mine="1", taken="mine", **from_here)
    for website in RULES:
        evaluate("0", website)
    sent = {website: Page.first.get(website) for website in RULES}
    compare(name, "set", {"rules": sent}, {"rules": {website: rule[1] for website, rule in RULES.items()}})
    records = json.loads(evaluate(READ_DATABASE, WEBSITE))
    compare(name, "set", {"website": records}, {"website": RECORDS})
    evaluate("void (document.cookie = 'theme=mine; max-age=9999')", WEBSITE)
    Page.first.clear()
    number = evaluate("count()")
    if number != 3:
        failures.append(f"{name}, indexedDB: the store counts on with {number} instead of 3")

subprocess.run([declared], check=True)
subprocess.run([removed], check=True)
for area in "local", "sync":
    del before[area]["options"]["declared"]
    before[area]["new"] = {}  # nixium removes values, not the objects around them
del websites[WEBSITE]["theme"]
websites[WEBSITE]["options"] = '{"mine":{"b":1,"a":"żółć"}}'
with browser(*run) as evaluate:
    compare(name, "removed", evaluate("read()"), before)
    compare(name, "removed", read_websites(evaluate), websites)
    compare_cookies("removed", mine="1", taken="mine", theme="mine")
    records = json.loads(evaluate(READ_DATABASE, WEBSITE))
    compare(name, "removed", {"website": records}, {"website": {"user": RECORDS["user"]}})

for apply in containers:
    test_containers(apply)

for file in Path(directory).rglob("corruption_info.json"):
    failures.append(f"{name}: the browser reports corruption in {file}")
if failures:
    sys.exit("\n".join(failures))
