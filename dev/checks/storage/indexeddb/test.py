import json
import subprocess
import sys
from pathlib import Path

import plyvel


def write(path, data):
    path.mkdir(parents=True)
    # The order only matters for a table, and this little stays in the log
    with plyvel.DB(
        str(path),
        create_if_missing=True,
        comparator=lambda a, b: (a > b) - (a < b),
        comparator_name=b"idb_cmp1",
    ) as database:
        for key, value in data.items():
            database.put(bytes.fromhex(key), bytes.fromhex(value))


def files(path):
    return {file.name: file.read_bytes() for file in path.glob("*")}


def run(database, backup, step):
    before = files(database)
    result = subprocess.run(
        [tool, database, backup],
        input=json.dumps({"declared": {}} | step),
        capture_output=True,
        text=True,
    )
    same = files(database) == before
    if result.returncode == 0:
        return "same" if same else "changed"
    return result.stderr.strip().split(".leveldb: ")[-1] + ("" if same else ", but changed")


tool, cases = sys.argv[1:]
for name, case in sorted(json.loads(Path(cases).read_text()).items()):
    database = Path(name, "id.indexeddb.leveldb")
    if "database" in case:
        write(database, case["database"])
    if "notes" in case:
        identity = case.get("identity", (database / "LOCK").stat().st_mtime_ns)
        notes = {"identity": identity, "records": {"test": case["notes"]}}
        (database / "nixium.json").write_text(json.dumps(notes))
    if "sqlite" in case:
        Path(name, "id").mkdir()
    for step in case["steps"]:
        print(f"{name}: {run(database, Path(name, 'backup'), step)}")
