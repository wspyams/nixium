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

def test_own():
    database, backup = Path("own/database"), Path("own/backup/id")
    before = {"same": "1", "options": '{"both":2,"mine":1}', "text": '"_secret"'}
    write(database, before)

    def set_storage(declared, previous={}):
        changes = json.dumps({"previous": previous, "declared": declared})
        old = files(database)
        subprocess.run([tool, database, backup], input=changes, text=True, check=True)
        is_same = files(database) == old
        return read(database), is_same

    declared = {"same": 1, "options": {"both": 2, "new": 3}, "text": "_secret", "_secrets": 1}
    after = before | {"options": '{"both":2,"mine":1,"new":3}', "_secrets": "1"}
    assert set_storage(declared) == (after, False)
    assert read(backup) == before
    assert set_storage(declared) == (after, True)
    assert set_storage({}) == (before, False)
    assert set_storage(declared, declared) == (after, False)
    assert set_storage({}) == ({"options": '{"mine":1}'}, False)
    set_storage({"changed": 1})
    with plyvel.DB(str(database)) as db:
        db.put(b"changed", b"2")
    set_storage({"changed": 2})
    assert set_storage({})[0]["changed"] == "2"

    # A kill can leave such a state next to notes, which count then
    database, backup = Path("killed/database"), Path("killed/backup/id")
    write(database, {"kind": '"text"', "secret": '"text"'})
    old = {"kind": "text", "secret": {"_secret": "/missing"}}
    declared = {"kind": {"new": 1}, "secret": "text"}
    after = {"kind": '{"new":1}', "secret": '"text"'}
    assert set_storage(declared, old) == (after, False)
    assert set_storage(declared, old) == (after, True)
    assert set_storage({}, old)[0] == {"kind": "{}", "secret": '"text"'}

    database, backup = Path("created/database"), Path("created/backup/id")
    set_storage({"_secret": 1})
    with plyvel.DB(str(database)) as db:
        db.put(b"mine", b"1")
    set_storage({"_secret": 2})
    assert read(backup) == {"_secret": "1", "mine": "1"}

tool, unreadable, cases = sys.argv[1:]
unreadable = json.loads(Path(unreadable).read_text())
test_own()
test_secrets({})
test_secrets({"token": '"own"', "options": "1"} | {key: '"own"' for key in unreadable})
results = {
    name: run(name, case) for name, case in json.loads(Path(cases).read_text()).items()
}
print(json.dumps(results, ensure_ascii=False, indent=2, sort_keys=True))
