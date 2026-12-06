"""Disposable SQLite witness; not the authoritative store, SQL, or save backend."""
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
import hashlib
import json
from pathlib import Path
import sqlite3
import sys
from tempfile import TemporaryDirectory
from threading import Barrier

SHA = "83d035bf3581522abc495dd26e98625044c23e1f442a9f6cf09cd1ecf7973b48"
VIEWS = {"chapter", "level"}
CAP = 125


def same(actual, expected, label):
    if actual != expected:
        raise ValueError(f"{label}: {actual!r} != {expected!r}")


def prepare(db):
    with closing(sqlite3.connect(db)) as conn, conn:
        conn.executescript("""
            create table wallet (acct text primary key, level integer not null, gems integer not null);
            create table claims (acct text, reward text, request text, primary key (acct, reward));
            create table pets (acct text, pet text, primary key (acct, pet));
            insert into wallet values ('test-a', 10, 119), ('test-b', 10, 119), ('early', 9, 119);
        """)


def claim(db, acct, view, request, key, reward, pet, *, interrupt=False):
    if view not in VIEWS or not request:
        return None
    with closing(sqlite3.connect(db, timeout=5)) as conn, conn:
        conn.execute("begin immediate")
        row = conn.execute("select level,gems from wallet where acct=?", (acct,)).fetchone()
        if not row or row[0] < 10:
            return None
        receipt = conn.execute("select reward from claims where acct=? and reward=?", (acct, key)).fetchone()
        if receipt:
            return receipt[0]
        if row[1] + reward > CAP:
            return None
        conn.execute("insert into claims values (?,?,?)", (acct, key, request))
        conn.execute("update wallet set gems=gems+? where acct=?", (reward, acct))
        if interrupt:
            raise RuntimeError("simulated rollback before pet grant")
        conn.execute("insert into pets values (?,?)", (acct, pet))
        return key


def state(db, acct):
    with closing(sqlite3.connect(db)) as conn:
        return (conn.execute("select gems from wallet where acct=?", (acct,)).fetchone()[0],
                conn.execute("select count(*) from claims where acct=?", (acct,)).fetchone()[0],
                conn.execute("select count(*) from pets where acct=?", (acct,)).fetchone()[0])


def claim_bundle(db, level, view, request, catalog, *, stop_after=None):
    """Mock one complete authored bundle, not a client or server endpoint."""
    if view not in VIEWS or not request or level not in catalog:
        return None
    key, lines = catalog[level]
    with closing(sqlite3.connect(db, timeout=5)) as conn, conn:
        conn.execute("begin immediate")
        if conn.execute("select top_completed from profile").fetchone()[0] < level:
            return None
        if conn.execute("select 1 from bundle where key=?", (key,)).fetchone():
            return key
        conn.execute("insert into bundle values (?,?)", (key, request))
        if stop_after == -1:
            raise RuntimeError("simulated interruption after receipt")
        for slot, line in enumerate(lines):
            conn.execute("insert into grant_line values (?,?,?)",
                         (key, slot, json.dumps(line, sort_keys=True, ensure_ascii=False)))
            if stop_after == slot:
                raise RuntimeError("simulated interruption")
        return key


def bundle_state(db):
    with closing(sqlite3.connect(db)) as conn:
        return conn.execute("select key,slot,payload from grant_line order by key,slot").fetchall()


def bundle_receipts(db):
    with closing(sqlite3.connect(db)) as conn:
        return conn.execute("select key,request from bundle order by key").fetchall()


def verify_full_bundles(chapters):
    catalog = {row["completion_level"]: (row["chest_claim_key"], row["chest_rewards"])
               for row in chapters}
    same(sorted(catalog), [10, 20, 30, 40, 50], "five completion thresholds")
    same(len({key for key, _ in catalog.values()}), 5, "five canonical claim keys")
    with TemporaryDirectory() as tmp:
        db = Path(tmp) / "full-bundles.sqlite"
        with closing(sqlite3.connect(db)) as conn, conn:
            conn.executescript("""
                create table profile (top_completed integer not null);
                create table bundle (key text primary key, request text not null);
                create table grant_line (key text, slot integer, payload text,
                                         primary key (key, slot));
                insert into profile values (0);
            """)
        expected = []
        receipts = []
        for level, (key, lines) in sorted(catalog.items()):
            first, second = ("level", "chapter") if level % 20 else ("chapter", "level")
            same(claim_bundle(db, level, first, f"early-{level}", catalog), None, "early bundle blocked")
            same(bundle_state(db), expected, "early bundle grants nothing")
            same(bundle_receipts(db), receipts, "early bundle records no receipt")
            with closing(sqlite3.connect(db)) as conn, conn:
                conn.execute("update profile set top_completed=?", (level,))
            for slot in range(-1, len(lines)):
                try:
                    claim_bundle(db, level, first, f"abort-{level}-{slot}", catalog, stop_after=slot)
                except RuntimeError as exc:
                    same(str(exc), "simulated interruption after receipt" if slot == -1
                         else "simulated interruption", "injected stop after write")
                else:
                    raise ValueError("interruption failed to fire")
                same(bundle_state(db), expected, "partial bundle rolled back")
                same(bundle_receipts(db), receipts, "receipt write also rolled back")
            same(claim_bundle(db, level, first, f"ok-{level}", catalog), key, "complete bundle")
            receipts.append((key, f"ok-{level}"))
            same(bundle_receipts(db), receipts, "first receipt persisted")
            same(claim_bundle(db, level, second, f"retry-{level}", catalog), key, "other view cold retry")
            same(bundle_receipts(db), receipts, "retry did not replace or duplicate its receipt")
            expected.extend((key, slot, json.dumps(line, sort_keys=True, ensure_ascii=False))
                            for slot, line in enumerate(lines))
            same(bundle_state(db), expected, "exact projected reward slots")
        with closing(sqlite3.connect(db)) as conn:
            same(conn.execute("select count(*) from bundle").fetchone()[0], 5, "five receipts")
        decoded = [json.loads(payload) for _, _, payload in bundle_state(db)]
        same(len(decoded), 23, "23 distinct authored reward lines")
        same(sum(line["amount"] for line in decoded if line["kind"] == "free_gems"),
             15, "15 free Gems awarded once across chests")
        same([line["pet_id"] for line in decoded if line["kind"] == "pet_entitlement"],
             ["guardian_dog", "owl"], "L20 dog coat is not another pet grant")
        later, = (line for line in decoded if line["kind"] == "later_world_token")
        same(later["usable_in_world1"], False, "L50 token remains later-world only")
    print("PASS: 5 full chapter bundles, 28 receipt/grant interruption points; 15 free Gems and 2 pets exactly once.")


def verify(pack):
    raw = (Path(pack) / "rewards_chapters.json").read_bytes()
    same(hashlib.sha256(raw).hexdigest(), SHA, "approved input pin")
    chapters = json.loads(raw)["chapters"]
    chapter = next(row for row in chapters if row["completion_level"] == 10)
    key = chapter["chest_claim_key"]
    reward, = (x["amount"] for x in chapter["chest_rewards"] if x["kind"] == "free_gems")
    pet, = (x["pet_id"] for x in chapter["chest_rewards"] if x["kind"] == "pet_entitlement")
    same((key, reward, pet), ("w1_chest_L10", 3, "guardian_dog"), "exact test lines")
    with TemporaryDirectory() as tmp:
        db = Path(tmp) / "chest.sqlite"
        prepare(db)
        for first, second in (("level", "chapter"), ("chapter", "level")):
            acct = "test-a" if first == "level" else "test-b"
            try:
                claim(db, acct, first, "failure", key, reward, pet, interrupt=True)
            except RuntimeError as exc:
                same(str(exc), "simulated rollback before pet grant", "injected failure")
            else:
                raise ValueError("expected rollback")
            same(state(db, acct), (119, 0, 0), "receipt/Gems rollback before pet grant")
            # Throw away the first response and retry through the other screen on a new connection.
            claim(db, acct, first, "original", key, reward, pet)
            same(claim(db, acct, second, "new-request", key, reward, pet), key, "lost-response retry")
            same(state(db, acct), (122, 1, 1), "one grant after cold reconnect")
        same(claim(db, "early", "chapter", "early-request", key, reward, pet), None, "completion required")
        same(state(db, "early"), (119, 0, 0), "no early grant")
        race = Path(tmp) / "race.sqlite"
        prepare(race)
        ready = Barrier(2)
        def compete(view):
            ready.wait(timeout=5)
            return claim(race, "test-a", view, "request-" + view, key, reward, pet)
        with ThreadPoolExecutor(max_workers=2) as pool:
            same(list(pool.map(compete, sorted(VIEWS))), [key, key], "two simultaneous submissions")
        same(state(race, "test-a"), (122, 1, 1), "one committed grant for same chest")
        same(state(race, "test-b"), (119, 0, 0), "separate account untouched")
    same(119 + reward * 2, CAP, "cap alone does not catch one duplicate")
    print("PASS: both screen orders, distinct request IDs, simultaneous claims, atomic rollback and cold retry.")
    print("L10 witness: one receipt, 122 lifetime Gems, one dog; disposable local SQLite only.")
    verify_full_bundles(chapters)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: chest_claim_atomic_fixture.py APPROVED_DATA_PACK_DIRECTORY")
    verify(sys.argv[1])
