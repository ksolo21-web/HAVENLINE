"""Isolated game-raid milestone lifecycle; no game state, rewards, or network."""
import json
from pathlib import Path
import sys

from combat_lab import load_source


def gate(level, state, thresholds):
    """Return a roster identity only; no eligibility grant or campaign lock."""
    shown, resolved = state["shown"], state["resolved"]
    pending = shown - resolved
    if pending:
        if len(pending) != 1:
            return "HOLD"
        milestone, = pending
        return milestone if thresholds[milestone] <= level else "HOLD"
    due = [key for key, threshold in thresholds.items()
           if threshold <= level and key not in resolved]
    if len(due) > 1:
        return "HOLD"  # priority between multiple overdue thresholds is not inferred
    if len(due) == 1:
        return due[0]
    return "HOLD" if level == 10 else "NORMAL"


def checkpoint(state):
    return json.dumps({key: sorted(ids) for key, ids in state.items()}, sort_keys=True)


def reopen(raw, thresholds):
    try:
        data = json.loads(raw)
    except (json.JSONDecodeError, TypeError):
        return None
    if type(data) is not dict or set(data) != {"shown", "resolved"}:
        return None
    for ids in data.values():
        if (type(ids) is not list or any(type(key) is not str or key not in thresholds for key in ids)
                or len(ids) != len(set(ids))):
            return None
    state = {key: set(ids) for key, ids in data.items()}
    if not state["resolved"] <= state["shown"] or len(state["shown"] - state["resolved"]) > 1:
        return None
    return state


def verify(pack):
    authored = load_source(pack)
    profiles = [row for row in authored.spawn if row.milestone]
    thresholds = {row.milestone: row.level for row in profiles}
    count = 0

    def check(got, expect, label):
        nonlocal count
        if got != expect:
            raise ValueError(f"{label}: {got!r} != {expect!r}")
        count += 1

    check(thresholds, {f"MR{level}": level for level in range(10, 51, 10)}, "authored thresholds")
    for milestone, level in thresholds.items():
        previous = {key for key, ordinal in thresholds.items() if ordinal < level}
        waiting = {"shown": previous.copy(), "resolved": previous.copy()}
        check(gate(level - 1, waiting, thresholds), "NORMAL", "not before threshold")
        check(gate(level, waiting, thresholds), milestone, "first qualifying raid")
        check(gate(min(level + 1, 50), waiting, thresholds), milestone, "delayed first qualifying raid")
        shown = {"shown": previous | {milestone}, "resolved": previous.copy()}
        resumed = reopen(checkpoint(shown), thresholds)
        check(resumed, shown, "shown survives cold reopen")
        check(gate(level, resumed, thresholds), milestone, "same milestone resumes")
        check(gate(level - 1, resumed, thresholds), "HOLD", "future unresolved marker cannot admit early")
        for outcome in ("won", "lost"):
            # A completed encounter resolves the one-time roster independent of reward result.
            resolved = {"shown": shown["shown"].copy(), "resolved": previous | {milestone}}
            durable = reopen(checkpoint(resolved), thresholds)
            check(durable, resolved, f"{outcome}: resolved survives cold reopen")
            check(gate(level, durable, thresholds), "HOLD" if level == 10 else "NORMAL",
                  f"{outcome}: no repeat")
    check(gate(30, {"shown": set(), "resolved": set()}, thresholds), "HOLD",
          "multiple overdue thresholds need an explicit rule")
    for raw in (
        '{"shown":[',
        None,
        '{"shown":["MR10"],"resolved":["MR20"]}',
        '{"shown":["MR10","MR10"],"resolved":[]}',
        '{"shown":["MR99"],"resolved":[]}',
        '{"shown":["MR10","MR20"],"resolved":[]}',
        '{"shown":true,"resolved":[]}',
    ):
        check(reopen(raw, thresholds), None, "inconsistent checkpoint denied")
    print(f"PASS: {count} milestone lifecycle checks; isolated authored-roster fixture only.")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: milestone_once_fixture.py APPROVED_DATA_PACK_DIRECTORY")
    verify(Path(sys.argv[1]))
