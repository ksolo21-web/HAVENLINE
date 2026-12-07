"""Compare two held-reward designs. Pure fixture; no default policy, accounts or grants."""
import argparse
from dataclasses import asdict, dataclass, replace
import json
from pathlib import Path

from calendar_clock_fixture import DAY, Decision, Receipt, Request, State, decide, pinned


@dataclass(frozen=True)
class Approval:
    key: str
    reward: str
    fixture_verified: bool


@dataclass(frozen=True)
class Entitlement:
    key: str
    reward: str


@dataclass(frozen=True)
class Book:
    track: State
    delivered: tuple = ()


def approved(row, proof):
    return (type(proof) is Approval and proof.fixture_verified is True
            and proof.key == row.key and proof.reward == row.reward)


def claim(book, req, clock, rows, *, mode=None, approval=None):
    status, next_track, receipt = decide(book.track, req, clock, rows)
    if status != "CLAIM":
        return status, book, receipt
    if receipt.disposition != "asset_held":
        return status, replace(book, track=next_track), receipt
    if mode not in ("hold_step", "pending_entitlement"):
        return "POLICY_UNSET", book, None
    if not approved(receipt, approval):
        if mode == "hold_step":
            return "ASSET_HELD", book, None
        return "CLAIM_PENDING", replace(book, track=next_track), receipt
    existing = Entitlement(receipt.key, receipt.reward)
    return "CLAIM_READY", Book(next_track, book.delivered + (existing,)), receipt


def fulfill(book, key, clock, approval, *, mode=None):
    if (clock.verified is not True or clock.account != book.track.account
            or type(clock.epoch) is not int or clock.epoch != book.track.epoch):
        return "SESSION_HELD", book, None
    if mode != "pending_entitlement":
        return "POLICY_HELD", book, None
    pending = next((r for r in book.track.receipts if r.key == key), None)
    if pending is None or pending.disposition != "asset_held" or not approved(pending, approval):
        return "NO_AUTHORIZED_PENDING", book, None
    entitlement = Entitlement(pending.key, pending.reward)
    if entitlement in book.delivered:
        return "FULFILL_REPLAY", book, entitlement
    return "FULFILLED", replace(book, delivered=book.delivered + (entitlement,)), entitlement


def reopen(book, epoch):
    # Round-trip fixture state only; not an application persistence or recovery adapter.
    payload = json.loads(json.dumps(asdict(book)))
    state = payload["track"]
    receipts = tuple(Receipt(**(row | {"request": Request(**row["request"])}))
                     for row in state["receipts"])
    return Book(State(**(state | {"receipts": receipts, "epoch": epoch})),
                tuple(Entitlement(**row) for row in payload["delivered"]))


def verify(pack):
    version, rows = pinned(pack)
    count = 0

    def eq(actual, expected):
        nonlocal count
        if actual != expected:
            raise AssertionError((actual, expected))
        count += 1

    principal = "synthetic-canonical"
    targets = {int(row["day"]): row for row in rows if row["grant_state"].startswith("candidate_hold")}
    eq(tuple(targets), (23, 26, 29, 30))
    for step in (23, 30):
        target = targets[step]
        key, reward = target["claim_key"], target["reward_type"]
        ok = Approval(key, reward, True)
        initial = Book(State(principal, 1, version))
        for ordinal in range(1, step):
            row = rows[ordinal - 1]
            proof = Approval(row["claim_key"], row["reward_type"], True)
            status, initial, _ = claim(initial, Request(f"prior-{ordinal}", version, ordinal),
                                       Decision(principal, 1, (100+ordinal)*DAY), rows,
                                       mode="hold_step", approval=proof)
            eq(status, "CLAIM_READY" if ordinal in targets else "CLAIM")
        req = Request(f"held-{step}", version, step)
        decision = Decision(principal, 1, (100+step)*DAY)
        eq(claim(initial, req, decision, rows, approval=ok), ("POLICY_UNSET", initial, None))
        for proof in (None, Approval(key, reward, 1), Approval(key, "wrong-reward", True),
                      Approval("wrong-claim", reward, True)):
            eq(claim(initial, req, decision, rows, mode="hold_step", approval=proof),
               ("ASSET_HELD", initial, None))

        if step < len(rows):
            eq(claim(initial, Request("fixture-skip-held", version, step+1),
                     replace(decision, utc_s=decision.utc_s+DAY), rows, mode="hold_step"),
               ("STEP_HELD", initial, None))
        # Hold-step alternative: successful readiness retry consumes the day only now.
        result, held, imm = claim(initial, req, decision, rows, mode="hold_step", approval=ok)
        eq(result, "CLAIM_READY")
        eq(held.track.lifetime_free, initial.track.lifetime_free)
        eq(imm.day, decision.utc_s//DAY)
        next_day = replace(decision, utc_s=decision.utc_s+DAY)
        late_result, late, late_receipt = claim(initial, req, next_day, rows, mode="hold_step", approval=ok)
        eq(late_result, "CLAIM_READY")
        eq(late_receipt.day, next_day.utc_s//DAY)
        eq(len(late.track.receipts), len(initial.track.receipts)+1)
        eq(held.delivered, initial.delivered + (Entitlement(key, reward),))
        eq(claim(held, req, decision, rows, mode="hold_step"), ("REPLAY", held, imm))
        eq(fulfill(held, key, decision, ok, mode="hold_step"), ("POLICY_HELD", held, None))

        # Pending alternative: a lost response, cold fixture replay and same account link.
        result, pending, accepted = claim(initial, req, decision, rows, mode="pending_entitlement")
        eq(result, "CLAIM_PENDING")
        eq(pending.delivered, initial.delivered)
        eq(len(pending.track.receipts), step)
        eq(pending.track.lifetime_free, initial.track.lifetime_free)
        cold = reopen(pending, 2)
        eq(cold, replace(pending, track=replace(pending.track, epoch=2)))
        old_clock, new_clock = decision, replace(decision, epoch=2)
        eq(claim(cold, req, new_clock, rows, mode="pending_entitlement"),
           ("REPLAY", cold, accepted))
        eq(fulfill(cold, key, old_clock, ok, mode="pending_entitlement"),
           ("SESSION_HELD", cold, None))
        eq(fulfill(cold, key, replace(new_clock, account="other-canonical"), ok,
                   mode="pending_entitlement"), ("SESSION_HELD", cold, None))
        eq(fulfill(cold, key, new_clock, Approval(key, reward, False), mode="pending_entitlement"),
           ("NO_AUTHORIZED_PENDING", cold, None))
        eq(fulfill(cold, key, new_clock, ok), ("POLICY_HELD", cold, None))
        next_req = Request(f"next-{step}", version, step + 1)
        today = claim(cold, next_req, new_clock, rows, mode="pending_entitlement")
        tomorrow = claim(cold, next_req, replace(new_clock, utc_s=new_clock.utc_s+DAY),
                         rows, mode="pending_entitlement")
        eq(today[0], "DAY_USED" if step < 30 else "STEP_HELD")
        eq(tomorrow[0], "CLAIM" if step < 30 else "STEP_HELD")
        next_ready, granted, entry = fulfill(cold, key, new_clock, ok, mode="pending_entitlement")
        eq(next_ready, "FULFILLED")
        eq(granted.track, cold.track)
        eq(granted.delivered, initial.delivered + (Entitlement(key, reward),))
        eq(fulfill(granted, key, new_clock, ok, mode="pending_entitlement"),
           ("FULFILL_REPLAY", granted, entry))
        eq(claim(granted, req, new_clock, rows, mode="pending_entitlement"),
           ("REPLAY", granted, accepted))
        reopened_after_delivery = reopen(granted, 3)
        after_clock = replace(new_clock, epoch=3)
        eq(fulfill(reopened_after_delivery, key, after_clock, ok, mode="pending_entitlement"),
           ("FULFILL_REPLAY", reopened_after_delivery, entry))
        eq(fulfill(initial, key, decision, ok, mode="pending_entitlement"),
           ("NO_AUTHORIZED_PENDING", initial, None))

    eq(sum(int(r["amount"]) for r in rows if r["reward_type"] == "free_gems"), 30)
    eq(sum(int(r["amount"])*int(r["token_minutes_each"]) for r in rows if r["token_minutes_each"]), 270)
    print(f"RESULT: PASS ({count}/{count} mock checks; no selected policy or live fulfillments)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pack", type=Path)
    verify(parser.parse_args().pack)
