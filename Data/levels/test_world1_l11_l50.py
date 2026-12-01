#!/usr/bin/env python3
"""Black-box regression checks for the World 1 rev 6 data verifier.

Every negative case runs the real CLI against an isolated, deliberately damaged
fixture. A case passes only when the process exits nonzero AND names the expected
failed guard. An exception, missing input or a failure of another guard alone
does not count as proof. The source checkout is never edited by these tests.
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
from typing import Callable


HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
VERIFIER = HERE / "verify_world1_l11_l50.py"
LATE = "world1_l11_l50.json"
EARLY = "world1_l01_l10.json"


@dataclass(frozen=True)
class Case:
    name: str
    guard: str
    mutate: Callable[[Path], None]


def edit_json(name: str, change: Callable[[dict], None]) -> Callable[[Path], None]:
    def mutate(data_dir: Path) -> None:
        path = data_dir / name
        document = json.loads(path.read_text(encoding="utf-8"))
        change(document)
        path.write_text(json.dumps(document, indent=2) + "\n", encoding="utf-8")
    return mutate


def late(change: Callable[[dict], None]) -> Callable[[Path], None]:
    return edit_json(LATE, change)


def level(document: dict, number: int) -> dict:
    return next(row for row in document["levels"] if row["local_level"] == number)


def set_at(path: tuple, value):
    def change(document):
        parent = document
        for key in path[:-1]:
            parent = parent[key]
        parent[path[-1]] = value
    return change


def remove_at(path: tuple):
    def change(document):
        parent = document
        for key in path[:-1]:
            parent = parent[key]
        del parent[path[-1]]
    return change


def tiny_actual_bill(number: int):
    """Keep real, positive item costs while forcing the actual bill to dip."""
    def change(document):
        row = level(document, number)
        for item in row["items"]:
            item["bill"] = {"wood": 1}
        row["bill_bundles"] = dict.fromkeys(row["bill_bundles"], 0)
        row["bill_bundles"]["wood"] = len(row["items"])
        row["bill_total_bundles"] = len(row["items"])
        row["raw_equiv_bundles"] = len(row["items"])
        row["raw_project_bundles"] = len(row["items"])
    return change


def append_forbidden_item(identifier: str):
    def change(document):
        level(document, 25)["items"].append({
            "id": identifier, "title": identifier,
            "bill": {"wood": 1}, "exists_in_0108": False,
            "source": "Deliberate negative test fixture",
        })
    return change


def append_bytes(name: str, extra: bytes):
    def mutate(data_dir):
        path = data_dir / name
        path.write_bytes(path.read_bytes() + extra)
    return mutate


def core_cases() -> list[Case]:
    cases = [
        Case("pinned early JSON tampering", "PIN119",
             edit_json(EARLY, lambda d: d["levels"][4]["bill_bundles"].__setitem__("wood", 112))),
        Case("pinned early CSV tampering", "PIN119",
             append_bytes("t85_rev4_1_w1_l01_l10.csv", b"\n")),
        Case("pinned early verifier tampering", "PIN119",
             append_bytes("verify_world1_l01_l10.py", b"\n# altered fixture\n")),
        Case("pinned early spec tampering", "PIN119",
             append_bytes("../../Docs/Design/L1-10-level-spec.md", b"\nAltered fixture.\n")),
        Case("rev6 CSV tampering", "SOURCE",
             append_bytes("t85_rev6_w1_l01_l50.csv", b"\n")),
        Case("missing level", "COVERAGE", late(lambda d: d["levels"].pop())),
        Case("duplicate level", "COVERAGE", late(lambda d: d["levels"].append(d["levels"][-1]))),
        Case("wrong level identity", "COVERAGE",
             late(lambda d: level(d, 20).__setitem__("level_key", "W1-L21"))),
        Case("source bill drift", "ROWS",
             late(lambda d: level(d, 11)["bill_bundles"].__setitem__("wood", 1))),
        Case("item cost drift", "ITEMS",
             late(lambda d: level(d, 11)["items"][0]["bill"].__setitem__("wood", 1))),
        Case("duplicate item ID", "ITEMS",
             late(lambda d: level(d, 11)["items"][1].__setitem__("id", level(d, 11)["items"][0]["id"]))),
        Case("M1 actual work dip", "M1", late(tiny_actual_bill(12))),
        Case("M2 actual raw pile dip", "M2", late(tiny_actual_bill(21))),
        Case("missing new content", "CONTENT",
             late(lambda d: level(d, 17).__setitem__("new_content", []))),
        Case("missing material unlock", "UNLOCKS",
             late(lambda d: level(d, 31)["unlocks"].remove("steel"))),
        Case("changed customer demand count", "DEMANDS",
             late(lambda d: level(d, 11).__setitem__("customer_demands", 0))),
        Case("changed frozen order size", "DEMANDS",
             late(lambda d: level(d, 11)["order_sizes_frozen"].__setitem__(0, 999))),
        Case("L10 to L11 camp-state break", "JOINS",
             late(lambda d: level(d, 11)["start_state"].__setitem__("truck", False))),
        Case("seventh survivor", "CUT",
             late(lambda d: level(d, 39)["end_state"].__setitem__("survivors", 7))),
        Case("raid seed drift", "RAIDS",
             late(lambda d: level(d, 25)["raid"]["test_fixture"].__setitem__("seed", 1))),
        Case("missing unit", "UNITS", late(lambda d: d["units"].pop("frame"))),
    ]
    for number in (32, 36, 39, 40, 42, 46, 48):
        cases.append(Case(f"M3 old dip L{number}", "M3", late(tiny_actual_bill(number))))
    for identifier in ("forge", "metal_bench", "material_counter", "truck_dock", "survivor_7"):
        cases.append(Case(f"cut item {identifier}", "CUT", late(append_forbidden_item(identifier))))
    cases.append(Case("post-L50 escalation", "CUT",
                      late(lambda d: d["rules"].__setitem__("post_l50_escalation", {"wolves_per_hour": 1}))))
    for key in ("rewarded_ads", "loot_boxes", "energy_wall"):
        cases.append(Case(f"forbidden field {key}", "PLEDGE",
                          late(lambda d, key=key: d["rules"].__setitem__(key, True))))
    cases.append(Case("forbidden mechanic in string value", "PLEDGE",
                      late(lambda d: level(d, 11)["prerequisites"].append("watch rewarded ads to unlock"))))
    for key, value in (("repair_free_at_or_below", 0), ("free_repair_threshold", 0.1)):
        cases.append(Case(f"forbidden free-repair entry {key}", "REPAIR",
                          late(lambda d, key=key, value=value: d["rules"].__setitem__(key, value))))
    cases.extend([
        Case("repair multiplier changed", "REPAIR",
             late(set_at(("rules", "repair", "fraction"), 0.0))),
        Case("repair rounds down", "REPAIR",
             late(set_at(("rules", "repair", "rounding"), "floor_per_material"))),
        Case("repair uses original price", "REPAIR",
             late(set_at(("rules", "repair", "level_price"), "original_price"))),
    ])
    for target in ("tools", "truck", "gates"):
        cases.append(Case(f"repair missing {target}", "REPAIR",
                          late(lambda d, target=target: d["rules"]["repair"]["applies_to"].remove(target))))
    return cases


def format_cases() -> list[Case]:
    def malformed(data_dir):
        (data_dir / LATE).write_text('{"levels": [', encoding="utf-8")

    def duplicate_key(data_dir):
        path = data_dir / LATE
        source = path.read_text(encoding="utf-8")
        path.write_text('{"schema": "duplicate",' + source.lstrip()[1:], encoding="utf-8")

    return [
        Case("malformed JSON", "INPUT", malformed),
        Case("duplicate JSON key", "INPUT", duplicate_key),
        Case("nonfinite JSON number", "INPUT",
             late(lambda d: level(d, 11).__setitem__("gross_work_min", float("nan")))),
        Case("unknown top-level field", "SCHEMA",
             late(lambda d: d.__setitem__("unrecognized_economy_rule", 999))),
    ]


def revision_cases() -> list[Case]:
    """Offline, daily and recipe cases are defined against the authored schema."""
    cases = [
        Case("source contract tampering", "SOURCE",
             append_bytes("t85_rev6_source_contract.json", b"\n")),
        Case("source commit tampering", "SOURCE",
             late(set_at(("source", "economy"), "unapproved source"))),
        Case("repair formula changed", "REPAIR",
             late(set_at(("rules", "repair", "formula"), "floor(0.35 * level_price * missing / max)"))),
        Case("offline starts before L11", "OFFLINE",
             late(set_at(("rules", "offline_production", "from_level"), 10))),
        Case("offline earns full active rate", "OFFLINE",
             late(set_at(("rules", "offline_production", "active_rate_multiplier"), 1))),
        Case("offline base cap changed", "OFFLINE",
             late(set_at(("rules", "offline_production", "base_cap_h"), 12))),
        Case("storehouse cap given without ownership", "OFFLINE",
             late(set_at(("rules", "offline_production", "cap_upgrade", "requires_owned"), False))),
        Case("storehouse upgrade cap changed", "OFFLINE",
             late(set_at(("rules", "offline_production", "cap_upgrade", "cap_h"), 24))),
        Case("unowned stations produce offline", "OFFLINE",
             late(set_at(("rules", "offline_production", "requires_owned_station"), False))),
        Case("station multiplier changed", "OFFLINE",
             late(set_at(("rules", "offline_production", "station_rate_multiplier"), 1))),
        Case("steel produced offline", "OFFLINE",
             late(lambda d: d["rules"]["offline_production"]["kinds"].append("steel"))),
        Case("smelter no longer active-only", "OFFLINE",
             late(lambda d: d["rules"]["offline_production"]["active_only"].remove("smelter"))),
        Case("backward clock produces credit", "OFFLINE",
             late(set_at(("rules", "offline_production", "backward_clock_credit"), 1))),
        Case("offline damage introduced", "OFFLINE",
             late(set_at(("rules", "offline_production", "damage_while_away"), True))),
        Case("daily starts before L11", "DAILY",
             late(set_at(("rules", "daily_goals", "from_level"), 10))),
        Case("daily goal count changed", "DAILY",
             late(set_at(("rules", "daily_goals", "goals_per_day"), 4))),
        Case("stale seven-minute daily reward", "DAILY",
             late(set_at(("rules", "daily_goals", "reward_hands_on_min"), 7))),
        Case("daily bank exceeds three days", "DAILY",
             late(set_at(("rules", "daily_goals", "bank_days"), 4))),
        Case("daily bank exceeds nine goals", "DAILY",
             late(set_at(("rules", "daily_goals", "bank_goals"), 12))),
        Case("daily becomes progression requirement", "DAILY",
             late(set_at(("rules", "daily_goals", "required_for_progression"), True))),
        Case("refinery consumes coal", "RECIPES",
             late(set_at(("rules", "recipes", "fuel", "inputs", "coal"), 1))),
        Case("steel recipe changed", "RECIPES",
             late(set_at(("rules", "recipes", "steel", "inputs", "coal"), 2))),
        Case("frame recipe changed", "RECIPES",
             late(set_at(("rules", "recipes", "frame", "inputs", "planks"), 1))),
        Case("frame recipe permitted offline", "RECIPES",
             late(set_at(("rules", "recipes", "frame", "active_only"), False))),
        Case("visual tier acquires combat stats", "CONTENT",
             late(lambda d: level(d, 18)["new_content"][0]["effect"].__setitem__("damage", 99))),
        Case("coal kiln loses production", "CONTENT",
             late(lambda d: level(d, 32)["new_content"][0].__setitem__("effect", {}))),
        Case("customer lane price share changed", "CONTENT",
             late(lambda d: level(d, 14)["new_content"][0].__setitem__("bill_share", 0.06))),
        Case("customer lane multiplier changed", "DEMANDS",
             late(set_at(("rules", "demand_policy", "lane_arrival_multiplier"), 1))),
        Case("timer gate introduced", "PLEDGE",
             late(set_at(("rules", "timer_gates", "W1-L11"), 12))),
        Case("required pet purchase", "PETS", late(append_forbidden_item("required_pet"))),
        Case("truck unlock moved", "TRUCK",
             late(set_at(("rules", "truck_first_level"), 9))),
        Case("aggregate demand total incorrect", "TOTALS",
             late(set_at(("totals_l11_l50", "demands"), 590))),
        Case("level exit omits paid item", "EXIT",
             late(lambda d: level(d, 50)["exit_requires"]["paid_level_items"].pop())),
        Case("S1 typical active-time spike", "S1",
             late(lambda d: level(d, 37)["pacing"].__setitem__("typical_active_min_p50", 10000))),
        Case("NG1 content carve removed", "NG1",
             late(lambda d: level(d, 14).__setitem__("new_content", []))),
    ]
    return cases


def invoke(data_dir: Path, cwd: Path) -> subprocess.CompletedProcess:
    return subprocess.run(
        [sys.executable, str(VERIFIER), "--data-dir", str(data_dir)],
        cwd=cwd, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        timeout=30, check=False,
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path, help="Write a machine-readable test report.")
    args = parser.parse_args()
    results = []

    def record(name, ok, detail):
        print(("PASS  " if ok else "FAIL  ") + name + (": " + detail if detail else ""))
        results.append({"name": name, "passed": bool(ok), "detail": detail})

    with tempfile.TemporaryDirectory(prefix="havenline-rev6-tests-") as temporary:
        temp = Path(temporary)
        baseline = invoke(HERE, temp)
        baseline_ok = baseline.returncode == 0 and "RESULT: PASS" in baseline.stdout
        record("positive unmodified data from unrelated working directory", baseline_ok,
               f"exit {baseline.returncode}")
        if not baseline_ok:
            print(baseline.stdout)
        else:
            for index, case in enumerate(core_cases() + revision_cases() + format_cases(), 1):
                fixture = temp / str(index)
                data_dir = fixture / "Data" / "levels"
                shutil.copytree(HERE, data_dir, ignore=shutil.ignore_patterns("__pycache__", "*.pyc"))
                doc = fixture / "Docs" / "Design" / "L1-10-level-spec.md"
                doc.parent.mkdir(parents=True)
                shutil.copy2(REPO / "Docs" / "Design" / "L1-10-level-spec.md", doc)
                try:
                    case.mutate(data_dir)
                    completed = invoke(data_dir, temp)
                    expected = re.search(r"^FAIL\s+" + re.escape(case.guard) + r"(?:\s|:|$)",
                                         completed.stdout, flags=re.MULTILINE)
                    ok = (completed.returncode != 0 and expected is not None
                          and "RESULT: FAIL" in completed.stdout
                          and "Traceback (most recent call last)" not in completed.stdout)
                    record(case.name, ok, f"exit {completed.returncode}; expected {case.guard}")
                    if not ok:
                        print(completed.stdout)
                except (OSError, KeyError, ValueError, IndexError, subprocess.TimeoutExpired) as exc:
                    record(case.name, False, f"test fixture or execution error: {exc}")
                finally:
                    shutil.rmtree(fixture)

    passed = sum(result["passed"] for result in results)
    failed = len(results) - passed
    report = {"schema": "havenline.rev6.failure_tests.v1", "passed": passed,
              "failed": failed, "total": len(results), "tests": results}
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"RESULT: {'FAIL' if failed else 'PASS'} ({passed}/{len(results)} tests)")
    return int(failed != 0)


if __name__ == "__main__":
    sys.exit(main())
