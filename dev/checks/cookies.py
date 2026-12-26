import json
import sqlite3
import subprocess
import sys
from contextlib import closing
from pathlib import Path

NAME, HOST = "name", "example.org"
FOREVER = 1 << 62
COLUMNS = {
    "creation_utc": 1,
    "host_key": HOST,
    "top_frame_site_key": "",
    "name": NAME,
    "value": "",
    "encrypted_value": b"",
    "path": "/",
    "expires_utc": FOREVER,
    "is_secure": 1,
    "is_httponly": 0,
    "last_access_utc": 1,
    "has_expires": 1,
    "is_persistent": 1,
    "priority": 1,
    "samesite": 1,
    "source_scheme": 2,
    "source_port": 443,
    "last_update_utc": 1,
    "source_type": 1,
    "has_cross_site_ancestor": 1,
}
OTHERS = [
    {"host_key": ".example.org", "encrypted_value": b"v10login"},
    {"name": "Name", "encrypted_value": b"v10login"},
    {"path": "/mine", "encrypted_value": b"v11login"},
    {"top_frame_site_key": "https://example.com", "encrypted_value": b"v10login"},
    {"host_key": "example.com", "encrypted_value": b"v10\xff\0"},
    {"host_key": "ended.example", "encrypted_value": b"v10login", "expires_utc": 1},
]


def connect(path):
    return closing(sqlite3.connect(path, autocommit=True))


def insert(database, row):
    row = COLUMNS | row
    marks = ", ".join("?" * len(row))
    database.execute(f"INSERT INTO cookies ({', '.join(row)}) VALUES ({marks})", [*row.values()])


def create(path, version=24):
    kinds = {str: "TEXT", int: "INTEGER", bytes: "BLOB"}
    columns = ", ".join(f"{name} {kinds[type(value)]} NOT NULL" for name, value in COLUMNS.items())
    with connect(path) as database:
        database.execute(f"CREATE TABLE cookies({columns})")
        database.execute(
            "CREATE UNIQUE INDEX cookies_unique_index ON cookies(host_key, top_frame_site_key, "
            "has_cross_site_ancestor, name, path, source_scheme, source_port)"
        )
        database.execute("CREATE TABLE meta(key LONGVARCHAR NOT NULL UNIQUE PRIMARY KEY, value LONGVARCHAR)")
        for key in "version", "last_compatible_version":
            database.execute("INSERT INTO meta VALUES (?, ?)", [key, version])
        for row in OTHERS:
            insert(database, row)

def cookies(path):
    with connect(path) as database:
        assert database.execute("PRAGMA integrity_check").fetchall() == [("ok",)]
        rows = database.execute(f"SELECT {', '.join(COLUMNS)} FROM cookies").fetchall()
    others = [tuple((COLUMNS | row).values()) for row in OTHERS]
    assert all(row in rows for row in others), "another cookie changed"
    return [dict(zip(COLUMNS, row)) for row in rows if row not in others]

def declare(path, step, secret):
    cookie = {
        "name": NAME,
        "host": HOST,
        "path": step.get("path", "/"),
        "port": 443,
        "isHTTPS": True,
        "secure": True,
        "httpOnly": step.get("httpOnly", False),
        "sameSite": "lax",
        "expires": step.get("expires"),
        "value": step["declared"] if "declared" in step else {"_secret": str(secret)},
    }
    is_declared = "declared" in step or "secret" in step
    declared = {f"{NAME};{HOST}{cookie['path']}": cookie} if is_declared else {}
    return subprocess.run(
        [tool, path, "backup"],
        input=json.dumps({"previous": {}, "declared": declared}),
        capture_output=True,
        text=True,
    )

def run(name, steps):
    directory = Path(name).absolute()
    directory.mkdir()
    path, secret = directory / "Cookies", directory / "secret"
    create(path)
    for step in steps:
        if "website" in step:
            with connect(path) as database:
                database.execute("DELETE FROM cookies WHERE host_key = ? AND name = ? AND path = '/' AND top_frame_site_key = ''", [HOST, NAME])
                if step["website"] is not None:
                    insert(database, {"encrypted_value": b"v10" + step["website"].encode()})
        secret.unlink(missing_ok=True)
        if step.get("secret") is not None:
            secret.write_text(step["secret"])
        result = declare(path, step, secret)
        assert result.returncode == 0, result.stderr
        print(f"{name}: {'refused' if 'not from here' in result.stderr else 'done'}")
        for row in cookies(path):
            assert not (row["value"] and row["encrypted_value"]), "the browser would delete it"
            assert row["has_cross_site_ancestor"] == 1, "the browser could not delete it"
            value = row["value"] or row["encrypted_value"].decode().removeprefix("v10")
            print(f"  {row['path']} {value}{' httpOnly' if row['is_httponly'] else ''}")
        with connect(path) as database:
            tables = database.execute("SELECT name FROM sqlite_master WHERE type = 'table'").fetchall()
            has_notes = ("nixium",) in tables
            notes = str(database.execute("SELECT * FROM nixium").fetchall()) if has_notes else ""
        assert '"value":"a"' not in notes, "the value is in the notes"


def unchanged(path, message):
    before = path.read_bytes()
    result = declare(path, {"declared": "a"}, None)
    assert result.returncode == 1 and message in result.stderr, result.stderr
    assert path.read_bytes() == before, message


tool, cases = sys.argv[1:]
for name, steps in sorted(json.loads(Path(cases).read_text()).items()):
    run(name, steps)

for version in 23, 25:
    create(path := Path(f"Cookies-{version}"), version)
    unchanged(path, "not known")
create(path := Path("Cookies-column"))
with connect(path) as database:
    database.execute("ALTER TABLE cookies ADD COLUMN later INTEGER")
unchanged(path, "not known")
create(path := Path("Cookies-locked"))
with connect(path) as database:
    database.execute("BEGIN IMMEDIATE")
    # Reading the file would drop the lock
    assert "locked" in declare(path, {"declared": "a"}, None).stderr
create(path := Path("Cookies-damaged"))
path.write_bytes(path.read_bytes()[:-4096])
unchanged(path, "")
assert not cookies(Path("Cookies-locked"))
assert declare(missing := Path("missing"), {"declared": "a"}, None).returncode == 1
assert not missing.exists()

create(path := Path("Cookies-traces"))
assert declare(path, {"declared": "made-up-login"}, None).returncode == 0
assert b"made-up-login" in path.read_bytes()
assert declare(path, {}, None).returncode == 0
assert b"made-up-login" not in path.read_bytes()
with connect(path) as database:
    assert not database.execute("SELECT 1 FROM sqlite_master WHERE name = 'nixium'").fetchall()
