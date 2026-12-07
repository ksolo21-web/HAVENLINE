"""Pure Lane C mock: no hosted clock, account, API or reward mutation."""
import argparse
import csv
from dataclasses import dataclass, replace
import hashlib
import io
import json
from pathlib import Path

PIN = {
    "calendar_rules.json": "af446f0654ce851dcf7cc647941d0282939654d3617720da9a7acdf768d00e90",
    "calendar_30day.csv": "a4cb7fe0c29d24abf09a7c823d38f8e16bdaa7d9669b6640e778262886c8ab58",
}
TRACK = "w1_first_30_claims"
DAY = 86400
CAP = 125


def pinned(pack):
    inputs = {}
    for path, digest in PIN.items():
        raw = (pack / path).read_bytes()
        if hashlib.sha256(raw).hexdigest() != digest:
            raise ValueError("calendar provenance mismatch")
        inputs[path] = raw
    rule = json.loads(inputs["calendar_rules.json"])
    rows = tuple(csv.DictReader(io.StringIO(inputs["calendar_30day.csv"].decode())))
    if (rule["track_id"] != TRACK or rule["status"] != "DRAFT_NOT_DEPLOYED"
            or rule["claims"]["free_ledger"]["world1_lifetime_cap"] != CAP
            or [row["claim_key"] for row in rows] != [f"{TRACK}:{i:02}" for i in range(1, 31)]):
        raise ValueError("unexpected draft calendar source")
    return rule["candidate_catalog_version"], rows


@dataclass(frozen=True)
class Decision:
    # Fixture inputs model a previously verified current session and shared UTC clock.
    account: str
    epoch: int
    utc_s: int
    verified: bool = True


@dataclass(frozen=True)
class Request:
    nonce: str
    catalog: str
    step: int


@dataclass(frozen=True)
class Receipt:
    request: Request
    day: int
    key: str
    reward: str
    units: int
    disposition: str


@dataclass(frozen=True)
class State:
    account: str
    epoch: int
    catalog: str
    high_water: int = 0
    lifetime_free: int = 0
    receipts: tuple = ()


def decide(state, req, clock, rows):
    if (clock.verified is not True or clock.account != state.account
            or type(clock.epoch) is not int or clock.epoch != state.epoch):
        return "SESSION_HELD", state, None
    if (type(req.step) is not int or type(req.nonce) is not str or not req.nonce
            or type(req.catalog) is not str or not req.catalog):
        return "QUOTE_HELD", state, None
    for prior in state.receipts:
        if prior.request.nonce == req.nonce:
            return (("REPLAY", state, prior) if prior.request == req
                    else ("RETRY_CHANGED", state, None))
    if type(clock.utc_s) is not int or clock.utc_s < state.high_water:
        return "CLOCK_HELD", state, None
    day = clock.utc_s // DAY
    if req.catalog != state.catalog:
        return "QUOTE_HELD", state, None
    if req.step != len(state.receipts) + 1 or req.step > len(rows):
        return "STEP_HELD", state, None
    if state.receipts and state.receipts[-1].day == day:
        return "DAY_USED", state, None
    row = rows[req.step - 1]
    units = int(row["amount"])
    free = units if row["reward_type"] == "free_gems" else 0
    if state.lifetime_free + free > CAP:
        return "CAP_HELD", state, None
    # Candidate asset rows can be recorded as held; none become usable from the mock.
    disposition = "asset_held" if row["grant_state"].startswith("candidate_hold") else "mock_reward"
    receipt = Receipt(req, day, row["claim_key"], row["reward_type"], units, disposition)
    return "CLAIM", replace(state, high_water=clock.utc_s, lifetime_free=state.lifetime_free + free,
                            receipts=state.receipts + (receipt,)), receipt


def verify(pack):
    catalog, rows = pinned(pack)
    checks = 0

    def eq(actual, expected):
        nonlocal checks
        if actual != expected:
            raise AssertionError((actual, expected))
        checks += 1

    start = State("fixture-canonical-a", 1, catalog, lifetime_free=92)
    accepted = Request("fixture-timeout", catalog, 1)
    t = 60 * DAY - 1
    outcome, first, receipt = decide(start, accepted, Decision(start.account, 1, t), rows)
    eq(outcome, "CLAIM")
    eq(first.lifetime_free, 94)
    eq(receipt.day, 59)
    eq(start.receipts, ())
    eq(decide(first, accepted, Decision(start.account, 1, t), rows), ("REPLAY", first, receipt))
    eq(decide(first, replace(accepted, step=2), Decision(start.account, 1, t), rows),
       ("RETRY_CHANGED", first, None))
    for malformed in (True, 1.0):
        eq(decide(first, replace(accepted, step=malformed), Decision(start.account, 1, t), rows),
           ("QUOTE_HELD", first, None))
    eq(decide(first, accepted, Decision(start.account, 1, t - DAY), rows), ("REPLAY", first, receipt))
    linked = replace(first, epoch=2, catalog="fixture-new-display")
    next_claim = Request("fixture-two", linked.catalog, 2)
    eq(decide(linked, accepted, Decision(start.account, 1, t), rows), ("SESSION_HELD", linked, None))
    eq(decide(linked, accepted, Decision(start.account, 2, t), rows), ("REPLAY", linked, receipt))
    eq(decide(linked, accepted, Decision("fixture-other", 2, t), rows), ("SESSION_HELD", linked, None))
    eq(decide(linked, next_claim, Decision(start.account, 2, t, False), rows), ("SESSION_HELD", linked, None))
    eq(decide(linked, next_claim, Decision(start.account, 2, t - DAY), rows), ("CLOCK_HELD", linked, None))
    eq(decide(linked, next_claim, Decision(start.account, 2, t), rows), ("DAY_USED", linked, None))
    eq(decide(linked, replace(next_claim, catalog=catalog), Decision(start.account, 2, t + 1), rows),
       ("QUOTE_HELD", linked, None))
    eq(decide(linked, replace(next_claim, step=3), Decision(start.account, 2, t + 8 * DAY), rows),
       ("STEP_HELD", linked, None))
    second_status, state, second = decide(linked, next_claim, Decision(start.account, 2, t + 1), rows)
    eq(second_status, "CLAIM")
    eq(second.day, 60)
    eq(second.key, f"{TRACK}:02")
    for step in range(3, 31):
        request = Request(f"fixture-step-{step}", state.catalog, step)
        when = (60 + step * 3) * DAY  # missed days cannot unlock additional claims
        outcome, new_state, entry = decide(state, request, Decision(start.account, 2, when), rows)
        eq(outcome, "CLAIM")
        eq(entry.key, f"{TRACK}:{step:02}")
        eq(entry.units, int(rows[step-1]["amount"]))
        eq(len(new_state.receipts), len(state.receipts) + 1)
        eq(decide(new_state, request, Decision(start.account, 2, when), rows), ("REPLAY", new_state, entry))
        state = new_state
    eq(state.lifetime_free, 122)
    eq(sum(r.units for r in state.receipts if r.reward == "free_gems"), 30)
    eq(sum(r.units * int(row["token_minutes_each"]) for r, row in zip(state.receipts, rows)
           if row["token_minutes_each"]), 270)
    eq(state.receipts[-1].disposition, "asset_held")
    eq(state.receipts[-1].reward, "calendar_utility_pickup_candidate")
    eq(decide(state, Request("fixture-31", state.catalog, 31),
              Decision(start.account, 2, t + DAY * 1000), rows), ("STEP_HELD", state, None))
    exact = replace(start, lifetime_free=123)
    exact_status, exact_next, _ = decide(exact, accepted, Decision(start.account, 1, t), rows)
    eq((exact_status, exact_next.lifetime_free), ("CLAIM", 125))
    full = replace(start, lifetime_free=124)
    eq(decide(full, accepted, Decision(start.account, 1, t), rows), ("CAP_HELD", full, None))
    # A different request racing on the same old snapshot is not a committed second claim.
    # Once the first result is the installed state, an alternate nonce cannot reissue its step.
    eq(decide(first, replace(accepted, nonce="fixture-racing"), Decision(start.account, 1, t), rows),
       ("STEP_HELD", first, None))
    print(f"RESULT: PASS ({checks}/{checks} isolated calendar checks; no live claims or grants)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pack", type=Path)
    verify(parser.parse_args().pack)
