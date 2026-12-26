import json
import subprocess
import sys
from pathlib import Path

import plyvel


def write(path, data):
    path.mkdir(parents=True)
    with plyvel.DB(str(path), create_if_missing=True) as db:
        for key, value in data.items():
            db.put(key.encode(), value.encode())


def read(path):
    if not path.exists():
        return None
    with plyvel.DB(str(path)) as db:
        return {key.decode(): value.decode() for key, value in db}


def files(path):
    return {file.name: file.read_bytes() for file in path.glob("*")}


def run(name, case):
    database = Path(name, "Local Extension Settings", "id")
    backup = Path(name, "backup", "id")
    if "before" in case:
        write(database, case["before"])
    if case.get("isCleared"):
        database.mkdir(parents=True)
        (database / "nixium.json").write_text('{"identity": 1, "secrets": {}}')

    current = database / "CURRENT"
    manifest = current.read_text() if current.exists() else None
    if name == "corrupt":
        current.write_text("MANIFEST-missing\n")

    before = files(database)
    result = subprocess.run(
        # LevelDB locks the whole file with fcntl, as this does
        (["flock", "--fcntl", database / "LOCK"] if name == "locked" else [])
        + [tool, database, backup],
        input=json.dumps(
            {
                "previous": case.get("previous", {}),
                "declared": case.get("declared", {}),
            }
        ),
        text=True,
    )
    same = database.exists() and files(database) == before
    if name == "corrupt":
        current.write_text(manifest)
    return {
        "data": read(database),
        "failed": result.returncode != 0,
        "sameFiles": same,
        "backup": read(backup),
    }


def test_secrets(before):
    root = Path("secrets" if before else "new-secrets")
    database, backup, secret = root / "database", root / "backup" / "id", root / "secret"
    root.mkdir()
    if before:
        write(database, before)

    def set_storage(declared):
        changes = json.dumps({"previous": {}, "declared": declared})
        subprocess.run([tool, database, backup], input=changes, text=True, check=True)
        for content in [*files(database).values(), *files(backup).values()]:
            assert b"old-secret" not in content or value == "old-secret"
        return read(database)

    declared = {"token": {"_secret": str(secret)}, **unreadable}
    for value in "old-secret", "new-secret", "":  # The last one keeps what is there.
        secret.write_text(value + "\n")
        token = json.dumps(value or "new-secret")
        assert set_storage(declared) == before | {"token": token}, value
    assert set_storage({}) == {key: value for key, value in before.items() if key != "token"}
    assert read(backup) == (before or None)

tool, unreadable, cases = sys.argv[1:]
unreadable = json.loads(Path(unreadable).read_text())
test_secrets({})
test_secrets({"token": '"own"', "options": "1"} | {key: '"own"' for key in unreadable})
results = {
    name: run(name, case) for name, case in json.loads(Path(cases).read_text()).items()
}
print(json.dumps(results, ensure_ascii=False, indent=2, sort_keys=True))
