"""Non-shipping T12 coordinate and release-scope verifier; no runtime/save writes."""
from __future__ import annotations
from dataclasses import dataclass
import argparse, hashlib, json
from pathlib import Path

SOURCE_SHA = "dc14be6be6093851355d79ef095fd5a1de72520b9fbdf65d9cf4ce89422a6fa1"
WORLDS, LEVELS = 10, 50
OWNERS = ("T32", *(f"T{x:02}" for x in range(44, 53)))
BANDS = tuple(f"band_{x}" for x in (
    "opening_frozen", "forest", "desert", "underwater", "sky",
    "volcanic", "swamp", "ruins", "underground", "alien"))

def integer(value: object, lo: int, hi: int) -> int:
    if type(value) is not int or not lo <= value <= hi:
        raise ValueError(f"expected an integer in {lo}..{hi}")
    return value

@dataclass(frozen=True, slots=True)
class Position:
    world_index: int
    local_level: int

    def __post_init__(self) -> None:
        integer(self.world_index, 1, WORLDS)
        integer(self.local_level, 1, LEVELS)

    @property
    def world_id(self) -> str:
        return f"world_{self.world_index:02}"

    @property
    def ordinal(self) -> int:
        return (self.world_index - 1) * LEVELS + self.local_level

    @classmethod
    def from_ordinal(cls, ordinal: int) -> Position:
        world, local = divmod(integer(ordinal, 1, WORLDS * LEVELS) - 1, LEVELS)
        return cls(world + 1, local + 1)

    @classmethod
    def from_planning_key(cls, world_id: str, local_level: int) -> Position:
        roots = tuple(f"world_{w:02}" for w in range(1, WORLDS + 1))
        if type(world_id) is not str or world_id not in roots:
            raise ValueError("not a proposed world key; legacy IDs need a separately accepted mapping")
        return cls(roots.index(world_id) + 1, local_level)

def load_contract(path: Path) -> dict:
    payload = path.read_bytes()
    if hashlib.sha256(payload).hexdigest() != SOURCE_SHA:
        raise ValueError("input differs from the reviewed source; recheck its authority before use")
    return json.loads(payload)

def overview(contract: dict) -> dict:
    if (contract["world_count"], contract["levels_per_world"],
        contract["planned_total_level_positions"]) != (WORLDS, LEVELS, WORLDS * LEVELS):
        raise ValueError("source topology does not match the reviewed 10x50 structure")
    if contract["release_scope"]["initial_release_worlds"] != [1] or contract["release_scope"]["later_update_worlds"] != list(range(2, WORLDS+1)):
        raise ValueError("initial and later release bounds differ")
    if len(contract["worlds"]) != WORLDS:
        raise ValueError("missing or extra worlds")
    planned = []
    for w, row in enumerate(contract["worlds"], 1):
        start, end = Position(w, 1), Position(w, LEVELS)
        expected = (w, start.world_id, OWNERS[w-1], BANDS[w-1], [1, LEVELS],
                    [start.ordinal, end.ordinal], "INITIAL_WORLD_RELEASE" if w == 1 else "LATER_CONNECTED_UPDATE")
        keys = ("world_index", "proposed_world_id", "content_owner_task", "existing_region_band_id",
                "local_level_range", "derived_campaign_ordinal_range", "delivery")
        if tuple(row[k] for k in keys) != expected:
            raise ValueError(f"world {w}: identity, owner, range or delivery drift")
        planned.append({"world_id": start.world_id, "owner": OWNERS[w-1], "region_band": BANDS[w-1],
            "local_range": [1, LEVELS], "internal_order_range": [start.ordinal,end.ordinal],
            "release_plan": expected[-1], "runtime_unlock_granted": False})
    return {
        "qa_only": True, "runtime_or_save_changes": False, "planned_positions": WORLDS * LEVELS,
        "initial_scope_positions": LEVELS, "later_scope_positions": (WORLDS-1)*LEVELS,
        "authoring_coverage_asserted": False, "legacy_conversion_applied": False,
        "ordinal_usable_as_legacy_or_player_facing_level": False,
        "world_state_at_end": "No inferred exit or reset; the next world requires its own released, authored gate.",
        "worlds": planned,
    }

def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pinned_contract", type=Path)
    args = parser.parse_args()
    print(json.dumps(overview(load_contract(args.pinned_contract)), indent=2))

if __name__ == "__main__":
    main()
