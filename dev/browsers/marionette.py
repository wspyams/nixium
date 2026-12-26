import contextlib
import json
import os
import socket
import subprocess
import time

LIMIT = 120

@contextlib.contextmanager
def browser(program, profile, pages=("about:blank",)):
    """Runs the browser and gives a function for the commands of Marionette"""
    port = profile / "MarionetteActivePort"
    port.unlink(missing_ok=True)
    process = subprocess.Popen(
        [program, "--headless", "--marionette", "--profile", profile, *pages],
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
