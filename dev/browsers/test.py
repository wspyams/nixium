import contextlib
import json
import os
import select
import subprocess
import sys
import time
from pathlib import Path

LIMIT = 120

@contextlib.contextmanager
def browser(program, directory, extension, identifier):
    """Runs the browser and gives a function that evaluates JavaScript in the extension"""
    commands, answers = os.pipe(), os.pipe()
    # The browser expects its DevTools pipe at the descriptors 3 and 4
    process = subprocess.Popen(
        ["sh", "-c", f'exec "$@" 3<&{commands[0]} 4>&{answers[1]}', "sh", program]
        + ["--headless=new", f"--user-data-dir={directory}", "--no-first-run"]
        + ["--no-sandbox", "--disable-gpu", "--password-store=basic"]
        + ["--remote-debugging-pipe", "--enable-unsafe-extension-debugging"],
        pass_fds=(commands[0], answers[1]),
        env=os.environ | {"XDG_CONFIG_HOME": os.environ["HOME"]},
        stderr=open("browser.log", "a"),
    )
    os.close(commands[0])
    os.close(answers[1])
    messages, last = b"", 0

    def call(method, session=None, **params):
        nonlocal messages, last
        last += 1
        message = {"id": last, "method": method, "params": params}
        if session:
            message["sessionId"] = session
        os.write(commands[1], json.dumps(message).encode() + b"\0")
        end = time.monotonic() + LIMIT
        while True:
            while b"\0" in messages:
                message, messages = messages.split(b"\0", 1)
                answer = json.loads(message)
                if answer.get("id") == last:
                    if "error" in answer:
                        sys.exit(f"{method}: {answer['error']['message']}")
                    return answer["result"]
            if not select.select([answers[0]], [], [], max(0, end - time.monotonic()))[0]:
                sys.exit(f"{method}: no answer")
            part = os.read(answers[0], 1 << 16)
            if not part:
                sys.exit(f"{method}: the browser ended")
            messages += part

    def evaluate(expression):
        result = call(
            "Runtime.evaluate",
            session,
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
        end = time.monotonic() + LIMIT
        while not (
            workers := [
                target["targetId"]
                for target in call("Target.getTargets")["targetInfos"]
                if target["url"] == f"chrome-extension://{identifier}/storage.js"
            ]
        ):
            assert time.monotonic() < end, "the extension does not start"
            time.sleep(0.05)
        session = call("Target.attachToTarget", targetId=workers[0], flatten=True)["sessionId"]
        while not evaluate("typeof count === 'function'"):
            assert time.monotonic() < end, "the extension does not start"
            time.sleep(0.05)
        yield evaluate
        call("Browser.close")
        assert process.wait(LIMIT) == 0, "The browser did not exit cleanly"
    finally:
        process.kill()
        process.wait()


def compare(name, step, actual, expected):
    for area, values in expected.items():
        if actual[area] != values:
            failures.append(f"{name}, {area}, {step}:\n  {actual[area]}\ninstead of\n  {values}")


name, program, directory, extension, identifier, declared, removed = sys.argv[1:]
run = (program, directory, extension, identifier)
failures = []
declared, removed = Path(declared), Path(removed)

with browser(*run) as evaluate:
    evaluate("create()")
    before = evaluate("read()")

subprocess.run([declared], check=True)
expected = json.loads(json.dumps(before))
for area in "local", "sync":
    expected[area]["options"]["declared"] = 2
    expected[area]["new"] = {"text": "日本", "list": [True, None, 1.5]}
record = {"text": "日本", "list": [True, None, 1.5, -7], "long": "100000 characters"}
expected["indexedDB"]["counted"].insert(0, [-1, record | {"id": -1}])
expected["indexedDB"]["named"].insert(1, ["new", record])
with browser(*run) as evaluate:
    compare(name, "set", evaluate("read()"), expected)
    number = evaluate("count()")
    if number != 3:
        failures.append(f"{name}, indexedDB: the store counts on with {number} instead of 3")

# The browser has now written to the same databases again
subprocess.run([removed], check=True)
for area in "local", "sync":
    del before[area]["options"]["declared"]
    before[area]["new"] = {}  # nixium removes values, not the objects around them
with browser(*run) as evaluate:
    compare(name, "removed", evaluate("read()"), before)

for file in Path(directory).rglob("corruption_info.json"):
    failures.append(f"{name}: the browser reports corruption in {file}")
if failures:
    sys.exit("\n".join(failures))
