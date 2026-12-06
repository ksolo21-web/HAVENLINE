#!/usr/bin/env python3
"""Run offline W1 Lane C Godot fixture checks in an isolated minimal project."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[3] / "HavenlineLevel1"
SOURCES = (
    "w1/online/rpc_fixture_fence.gd",
    "w1/online/save_fixture_session.gd",
    "w1/online/deletion_fixture.gd",
    "w1/online/elapsed_time_fixture.gd",
    "w1/store/wallet_fixture.gd",
    "w1/store/creator_role_fixture.gd",
    "w1/rewards/calendar_fixture.gd",
)
SUITES = (
    ("rpc_fixture_fence", "RPC FENCE", 46),
    ("save_fixture_session", "SAVE SESSION", 40),
    ("deletion_fixture", "DELETION", 29),
    ("elapsed_time_fixture", "ELAPSED TIME", 56),
    ("wallet_fixture", "WALLET", 37),
    ("creator_role_fixture", "CREATOR ROLE", 30),
)
CALENDAR = ("calendar_fixture", "CALENDAR", 65)
CALENDAR_DIGEST = "a4cb7fe0c29d24abf09a7c823d38f8e16bdaa7d9669b6640e778262886c8ab58"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot", help="Godot 4.7.2 executable")
    parser.add_argument("--calendar-fixture", type=Path, help="Exact calendar CSV from the verified design archive")
    args = parser.parse_args()
    calendar = args.calendar_fixture.read_bytes() if args.calendar_fixture is not None else None
    if calendar is not None and hashlib.sha256(calendar).hexdigest() != CALENDAR_DIGEST:
        raise SystemExit("CALENDAR CSV SHA256 MISMATCH")
    suites = (*SUITES, CALENDAR) if calendar is not None else SUITES
    with TemporaryDirectory(prefix="havenline-w1-c-fixtures-") as profile:
        root = Path(profile)
        project = root / "project"
        project.mkdir()
        (project / "project.godot").write_text('[application]\nconfig/name="Havenline Lane C offline fixtures"\n')
        env = dict(os.environ)
        for kind in ("CONFIG", "DATA", "CACHE", "STATE"):
            path = root / kind.lower()
            path.mkdir()
            env[f"XDG_{kind}_HOME"] = str(path)
        version = subprocess.check_output([args.godot, "--version"], env=env, text=True).strip()
        if not re.match(r"^4\.7\.2(?:\.|$)", version):
            raise SystemExit(f"GODOT VERSION MISMATCH: {version}")
        if calendar is not None:
            (project / "calendar-fixture.csv").write_bytes(calendar)
        scripts = tuple(f"tests/w1/c/test_{suite[0]}.gd" for suite in suites)
        for filename in (*SOURCES, *scripts):
            target = project / filename
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / filename, target)
        for script, (_, label, assertions) in zip(scripts, suites, strict=True):
            result = subprocess.run(
                [args.godot, "--headless", "--path", str(project), "--script", f"res://{script}"],
                env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=60,
            )
            print(result.stdout, end="")
            marker = f"W1 C {label}: PASS ({assertions}/{assertions} checks;"
            if result.returncode != 0 or marker not in result.stdout or re.search(r"(?m)^(SCRIPT ERROR|ERROR):", result.stdout):
                raise SystemExit(f"Fixture suite failed or evidence missing: {label}")
    if calendar is None:
        print("CALENDAR NOT RUN (exact pinned CSV not supplied)")
    print(f"RESULT: PASS ({sum(item[2] for item in suites)} offline Lane C assertions; not integrated CI)")


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.SubprocessError) as error:
        sys.exit(str(error))
