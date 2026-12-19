#!/usr/bin/env python3
"""Round-trip actual zero-cost preview saves through a rollback and re-upgrade."""
import argparse
from copy import deepcopy
from fnmatch import fnmatchcase
from hashlib import sha256
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[4]
REPO = "https://github.com/ksolo21-web/HAVENLINE.git"
# Reviewed final PR heads. Never execute a moving PR ref on a CI runner.
HEADS = {198: "cbd99f210b89795059ed728ff6021504c296643e",
         199: "a5ede26a1f9730f2faafbe83571e21314ec9bc9a"}
PROJECT = "HavenlineLevel1"
BRIDGE = Path(__file__).with_name("bridge.gd").resolve()
PRIMARY = "field-inventory-v1.json"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def git(directory, *args, stdin=None):
    return subprocess.check_output(["git", *args], cwd=directory, text=True, input=stdin,
                                   env=dict(os.environ, GIT_TERMINAL_PROMPT="0",
                                            GIT_LFS_SKIP_SMUDGE="1")).strip()


def checkout(path, number, sha):
    """Read only the script/data slice. All checkout metadata is disposable."""
    git(path, "init", "-q")
    cached = subprocess.run(["git", "cat-file", "-e", sha + "^{commit}"],
                            cwd=ROOT, stderr=subprocess.DEVNULL).returncode == 0
    if cached:
        objects = git(ROOT, "rev-parse", "--path-format=absolute", "--git-path", "objects")
        (path / ".git/objects/info/alternates").write_text(objects + "\n")
    else:
        git(path, "remote", "add", "origin", REPO)
        git(path, "fetch", "-q", "--depth=1", "--filter=blob:none", "--no-tags",
            "origin", f"refs/pull/{number}/head")
        require(git(path, "rev-parse", "FETCH_HEAD") == sha, f"#{number} moved, review the new head")
    paths = [f"{PROJECT}/*.gd", f"{PROJECT}/levels/data/*.json", f"{PROJECT}/data/missions/*.json",
             f"{PROJECT}/tests/fixtures/w1_l10_start_v18.json"]
    if not cached:
        # Batch the partial clone's missing blobs. Otherwise restore may open
        # one network connection per script in a fresh Actions checkout.
        blobs = set()
        for row in git(path, "ls-tree", "-r", sha, "--", PROJECT).splitlines():
            info, filename = row.split("\t", 1)
            if any(fnmatchcase(filename, pattern) for pattern in paths):
                blobs.add(info.split()[2])
        git(path, "-c", "fetch.negotiationAlgorithm=noop", "fetch", "origin", "--no-tags",
            "--no-write-fetch-head", "--recurse-submodules=no", "--filter=blob:none", "--stdin",
            stdin="\n".join(sorted(blobs)) + "\n")
    git(path, "restore", "--worktree", "--source=" + sha, "--", *paths)
    project = path / PROJECT
    (project / "project.godot").write_text("config_version=5\n")
    return project


def phase(godot, project, profile, action):
    cmd = [godot, "--headless", "--audio-driver", "Dummy", "--path", str(project),
           "--script", str(BRIDGE), "--", "--l1-disposable-profile=" + str(profile), action]
    process = subprocess.run(cmd, capture_output=True, text=True)
    wire = [line[5:] for line in process.stdout.splitlines() if line.startswith("WIRE ")]
    if process.returncode or len(wire) != 1 or "ERROR:" in process.stderr:
        print(process.stderr, flush=True)
        raise ValueError(f"{action} could not load {project.name}, exit {process.returncode}")
    state = json.loads(wire[0])
    if action != "repair":
        envelope = json.loads((profile / PRIMARY).read_bytes())
        require(sha256(envelope["payload"].encode()).hexdigest() == envelope["sha256"], "checksum")
        require(json.loads(envelope["payload"]) == state, f"{action} changed progress on disk")
    return state


def check_repair(godot, source, profile, saved):
    # Reproduce Warden's broken missions section with a valid envelope. A live
    # purchase must defer even the normally automatic repair publication.
    damaged = deepcopy(saved)
    damaged["world"]["missions"]["local"]["weeks"] = 18
    payload = json.dumps(damaged, separators=(",", ":"))
    primary = profile / PRIMARY
    primary.write_text(json.dumps(dict(format=1, payload=payload, sha256=sha256(payload.encode()).hexdigest())))
    before = primary.read_bytes()
    lock = profile / "field-inventory-v1.lock"
    lock.mkdir()
    (lock / f"owner-{os.getpid()}").touch()
    stage = lock / "inventory.stage"
    stage.write_bytes(before[:100])
    restored = phase(godot, source, profile, "repair")
    require(primary.read_bytes() == before and stage.read_bytes() == before[:100], "purchase files rewritten")
    expected = deepcopy(saved)
    ledger = expected["world"].pop("missions")["local"]
    repaired = restored["world"].pop("missions")["local"]
    require(restored == expected and repaired["weeks"] == 0, "mission repair damaged camp")
    require(repaired["earned"] == ledger["earned"], "lifetime Gems lost")
    for key in ("gems", "purchased_gems"):
        require(repaired["bank"][key] == ledger["bank"][key], f"{key} lost")
    for key in ledger["claims"]:
        if key.startswith("external/"):
            require(repaired["claims"][key] is True, "external receipt lost")


def exercise(godot, number, sha):
    with tempfile.TemporaryDirectory() as work, tempfile.TemporaryDirectory(
            prefix="havenline-l1-v3-cross-", dir="/tmp") as slot:
        source = checkout(Path(work), number, sha)
        profile = Path(slot)
        (profile / "L1-DISPOSABLE").write_text("HAVENLINE-ALFRED-V3-DISPOSABLE\n")
        state = phase(godot, source, profile, f"write-{number}")
        ledger = state["world"]["missions"]["local"]
        require(state["settlement"]["level"] == 10 and ledger["owned"]["title"], "empty seed")
        require(ledger["bank"]["purchased_gems"] == 150 and ledger["bank"]["gems"] >= 5,
                "missing purchased or free balance")
        require(ledger["claims"]["external/purchase/paid"], "missing purchase receipt")
        if number == 198:
            shop = state["world"]["store_v1"]
            require(shop["gems"] == 36 and shop["tokens"]["skip_30"] == 3 and shop["owned"]["pennant"]
                    and set(shop["receipts"]) == {"pack", "starter"}, "invalid preview purchase")
        state["world"]["compat_revision"] = 1
        for action, build in [("rollback", ROOT / PROJECT), ("reopen", source)]:
            actual = phase(godot, build, profile, action)
            require(actual == state, f"{action} did not preserve the complete L10 wire state")
        check_repair(godot, source, profile, state)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    args = parser.parse_args()
    failed = False
    for number, sha in HEADS.items():
        row = dict(case=f"#{number} rollback and re-upgrade", fixture=f"L10 at {sha}", passed=False)
        try:
            exercise(args.godot, number, sha)
            row.update(passed=True, outcome="Full state preserved. Locked repair kept balances and receipts.")
        except (OSError, subprocess.CalledProcessError, ValueError, KeyError, TypeError) as error:
            failed = True
            row.update(outcome=str(error))
        print("COMPAT", json.dumps(row), flush=True)
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(main())
