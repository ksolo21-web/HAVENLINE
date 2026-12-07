"""Lane B mock: identical raid and clock, with owl notice separate from attendance."""
from dataclasses import dataclass
from hashlib import sha256
from pathlib import Path
import argparse
import json
from free_pet_scope_fixture import authored_pets, _project

RAID_SHA = "d2c974e59b184d3862780e238a6fad3ca6c2100c2336b3f46953874445acd793"
BASE_CUES = ("warning", "reveal", "attack")


@dataclass(frozen=True)
class Ticket:
    raid: str
    at: int
    warning_s: int
    reveal_s: int
    roster: tuple
    sides: tuple


def render(ticket, tick, actor, seen, selector):
    """Set of mock cues visible at this active tick; no scheduling or grant writes."""
    key = lambda cue: (ticket.raid, cue)
    cues = [name for name, when in zip(
        BASE_CUES, (ticket.at - ticket.warning_s, ticket.at - ticket.reveal_s, ticket.at)
    ) if when <= tick and key(name) not in seen]
    # Neither selector is a live decision. No default until the cue meaning is reviewed.
    lead = {"lab-warning": ticket.warning_s, "lab-reveal": ticket.reveal_s}.get(selector)
    if (lead is not None and type(actor["hp"]) is int and actor["hp"] > 0
            and actor["candidate"] is True
            and ticket.at - lead - 15 <= tick < ticket.at - lead
            and key("owl") not in seen):
        cues.insert(0, "owl")
    return tuple(cues)


def verify(pack):
    source = (pack / "raid_bands.json").read_bytes()
    if sha256(source).hexdigest() != RAID_SHA:
        raise ValueError("raid pack provenance mismatch")
    bands = json.loads(source)
    mr = next(x for x in bands["milestones"] if x["id"] == "MR30")
    if mr["threshold"] != 30 or not sum(mr["mix"].values()) == mr["slots"] == 8:
        raise ValueError("unexpected MR30 source record")
    if (bands["warning_generic_s"], bands["warning_reveal_s"]) != (300, 60):
        raise ValueError("unexpected ordinary cue timing")
    # Sides and active clock are fixture values, not an admission/side-policy assertion.
    t = Ticket("lab-MR30", 1000, 300, 60, tuple(sorted(mr["mix"].items())), ("E", "S"))
    pets, claims = authored_pets(pack)
    base = dict(verified_test_snapshot=True, world="world_01", level_completed=30,
                chest_claim_keys=["w1_chest_L30"], equipped_pet="owl", active_session=True)
    count = 0

    def eq(got, expected):
        nonlocal count
        if got != expected:
            raise AssertionError((got, expected))
        count += 1

    for selector, opening, ordinary in (("lab-warning", 685, 700), ("lab-reveal", 925, 940)):
        for attendance in (False, True):
            for patch, hp, eligible in (({}, 12, True), ({}, 0, False), ({}, True, False),
                    ({"equipped_pet": None}, 12, False), ({"active_session": False}, 12, False),
                    ({"chest_claim_keys": []}, 12, False)):
                snapshot = dict(base, **patch)
                actor = dict(hp=hp, candidate=_project(snapshot, pets, claims)["owl_notice_candidate"],
                             mock_camp_attendance=attendance)
                before = json.dumps([snapshot, actor], sort_keys=True)
                t_before = repr(t)
                for tick in (opening - 1, opening, opening + 14, ordinary, 1000):
                    base_cues = tuple(c for c, when in zip(BASE_CUES, (700, 940, 1000)) if tick >= when)
                    eq(render(t, tick, actor, set(), None), base_cues)
                    eq(render(t, tick, actor, set(), "unreviewed"), base_cues)
                    eq(render(t, tick, actor, set(), selector),
                       (("owl",) if eligible and opening <= tick < ordinary else ()) + base_cues)
                # Reopening, toggling and a later active tick cannot replay a recorded cue.
                # This is a mocked receipt from C, not proof of atomic persistence.
                persisted = {tuple(row) for row in json.loads(json.dumps([[t.raid, "owl"]]))}
                eq(render(t, opening + 1, dict(actor, candidate=False), persisted, selector),
                   render(t, opening + 1, actor, persisted, None))
                eq(render(t, opening + 2, actor, persisted, selector),
                   render(t, opening + 2, actor, persisted, None))
                eq(render(t, opening + 2, actor, {("other-raid", "owl")}, selector),
                   (("owl",) if eligible else ()) + render(t, opening + 2, actor, set(), None))
                eq(json.dumps([snapshot, actor], sort_keys=True), before)
                eq(repr(t), t_before)
                eq(persisted, {(t.raid, "owl")})
    print(f"RESULT: PASS ({count}/{count} isolated checks; no live cue selection)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pack", type=Path)
    verify(parser.parse_args().pack)
