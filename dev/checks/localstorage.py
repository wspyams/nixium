import fcntl
import json
import subprocess
import sys
from pathlib import Path
from time import time as now

import plyvel

ORIGIN = "https://example.org"
OTHERS = {
    b"META:https://example.org.example": b"\x08\x01\x10\x0a",
    b"_https://example.org.example\0\x01login": b"\x01token",
    b"META:https://example.org/^0https://example.com": b"\x08\x01\x10\x0c",
    b"_https://example.org/^0https://example.com\0\x01login": b"\x01token2",
    b"METAACCESS:https://example.org.example": b"\x08\x01",
    b"_https://example.org.example\0\x00\xd8\x00": b"\x02\xff",
}

def encode(text):
    try:
        return b"\x01" + text.encode("latin-1")
    except UnicodeEncodeError:
        return b"\x00" + text.encode("utf-16-le")

def decode(data):
    return data[1:].decode("utf-16-le" if data[0] == 0 else "latin-1")

def raw(text):
    return text.encode().decode("unicode_escape").encode("latin-1")

def numbers(data):
    """The fields of a protocol buffer, each a tag and seven bits per byte"""
    result = []
    while data:
        end = next(i for i, byte in enumerate(data) if i > 0 and byte < 0x80) + 1
        result.append(sum((byte & 0x7F) << (7 * i) for i, byte in enumerate(data[1:end])))
        data = data[end:]
    return result

def prefix(origin):
    return f"_{origin}\0".encode()

def website(path, values):
    path.mkdir(parents=True, exist_ok=True)
    with plyvel.DB(str(path), create_if_missing=True) as database:
        for key, value in values.items():
            if value is None:
                database.delete(prefix(ORIGIN) + encode(key))
            else:
                database.put(prefix(ORIGIN) + encode(key), encode(value))
        if values:
            database.put(f"META:{ORIGIN}".encode(), b"\x08\x01\x10\x01")

def files(path):
    # Reading a locked file would drop the lock
    return {
        file.relative_to(path): file.read_bytes()
        for file in path.rglob("*")
        if file.is_file() and file.name != "LOCK"
    }

def shorten(text):
    return text if len(text) < 1000 else f"{len(text)} characters"

def run(name, case):
    profile, backup = Path(name, "profile"), Path(name, "backup", "leveldb")
    database = profile / "Local Storage" / "leveldb"
    if not case.get("fresh"):
        website(database, case.get("before", {}))
        with plyvel.DB(str(database)) as data:
            records = {raw(k): raw(v) for k, v in case.get("records", {}).items()}
            for key, value in ({b"VERSION": b"1"} | OTHERS | records).items():
                data.put(key, value)
    for file, content in case.get("files", {}).items():
        (profile / file).parent.mkdir(parents=True, exist_ok=True)
        (profile / file).write_text(content)
    if "locked" in case:
        lock = open(database / "LOCK", "r+")
        fcntl.lockf(lock, fcntl.LOCK_EX)

    for step in case["steps"]:
        if "website" in step:
            website(database, step["website"])
        before = files(profile)
        declared = {ORIGIN: step["declared"]} if "declared" in step else {}
        result = subprocess.run(
            [tool, database, backup],
            input=json.dumps({"previous": {}, "declared": declared}),
            capture_output=True,
            text=True,
        )
        assert "secret" not in result.stderr, result.stderr
        assert not list(backup.parent.glob("*.new")) + list(backup.parent.glob("*.original"))
        if files(profile) == before:
            message = result.stderr.strip().split("/leveldb: ")[-1]
            print(f"{name}: {message or 'same'}")
            continue
        assert result.returncode == 0, result.stderr
        print(f"{name}: changed")

        with plyvel.DB(str(database)) as data:
            records = dict(data)
        if not case.get("fresh"):
            assert OTHERS.items() <= records.items()
        start = prefix(ORIGIN)
        own = {key[len(start) :]: value for key, value in records.items() if key.startswith(start)}
        metadata = records.get(f"META:{ORIGIN}".encode())
        if own:
            time, size = numbers(metadata)
            assert abs(time / 1e6 - 11644473600 - now()) < 3600
            assert size == sum(len(key) + len(value) for key, value in own.items())
        else:
            assert metadata is None
        for key, value in own.items():
            print(f"  {decode(key)} = {shorten(decode(value))}")

    kept = backup.parent / "leveldb.json"
    if kept.exists():
        assert kept.stat().st_mode & 0o777 == 0o600
        for key, value in json.loads(kept.read_text())[ORIGIN].items():
            print(f"{name}: replaced {key} = {value}")


tool, cases = sys.argv[1:]
for name, case in sorted(json.loads(Path(cases).read_text()).items()):
    run(name, case)
