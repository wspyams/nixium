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


tool, cases = sys.argv[1:]
results = {
    name: run(name, case) for name, case in json.loads(Path(cases).read_text()).items()
}
print(json.dumps(results, ensure_ascii=False, indent=2, sort_keys=True))
