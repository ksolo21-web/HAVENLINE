"""Pure World 1 outside-danger fixture rules; does not access clock, stock or saves."""
from __future__ import annotations

import re
from dataclasses import dataclass
from typing import Mapping

from combat_lab import integer, require

DANGERS = frozenset(("roaming", "guarded_spots", "survivor_hunters", "elites", "scavengers", "spoilage"))
L11_PATCH = frozenset(("roaming", "survivor_hunters", "scavengers"))
LOSS_TYPES = frozenset({"scavengers", "spoilage"})
BUCKETS = frozenset({"exposed_stock", "carried", "protected_stock"})
COUNTER_PROVENANCE = "eligible_raw_bundle_counts_same_material_fixture_only"
ZERO_LOSS_STATUSES = frozenset({
    "away_or_paused",
    "protected_material_or_storage",
    "spoilage_only_affects_raw_meat",
    "caps_or_reserve_protect_all",
})


def level11_fixture(*, keep_guard_continuity: bool) -> frozenset[str]:
    """Two C19 witnesses; literal patch vs patch with historical L8 guard continuity."""
    require(type(keep_guard_continuity) is bool, "C19 interpretation must be explicit")
    return L11_PATCH | {"guarded_spots"} if keep_guard_continuity else L11_PATCH


@dataclass(frozen=True)
class Snapshot:
    """All counts must use the same material; no cross-material pooling."""
    active: bool
    exposed_stock: int
    carried: int
    protected_stock: int
    remaining_objective: int
    session_harvest: int
    session_losses: int
    level_bill: int
    level_losses: int

    def validate(self):
        require(type(self.active) is bool, "invalid active-session fixture")
        for name, value in vars(self).items():
            if name != "active":
                integer(value, 0, 2**31 - 1)
        require(self.session_losses <= self.level_losses, "inconsistent cumulative losses")


@dataclass(frozen=True)
class Event:
    id: str
    danger: str
    material: str
    bucket: str
    requested: int
    counter_provenance: str = COUNTER_PROVENANCE

    def validate(self):
        require(isinstance(self.id, str) and re.fullmatch(r"fixture_[a-z0-9_]{1,48}", self.id) is not None,
                "bad event alias")
        require(isinstance(self.danger, str) and isinstance(self.bucket, str)
                and self.danger in LOSS_TYPES and self.bucket in BUCKETS, "unknown or non-material-loss danger")
        require(isinstance(self.material, str) and self.material in {"raw_meat", "wood", "stone", "smoked_meat", "rubber"},
                "not an approved material fixture")
        require(self.counter_provenance == COUNTER_PROVENANCE, "wrong lab units/provenance")
        integer(self.requested, 0, 2**31 - 1)


@dataclass(frozen=True)
class Witness:
    event: Event
    accepted_units: int
    status: str
    would_apply: bool = False

    def validate_replay(self) -> None:
        require(self.would_apply is False, "loss witness is not inert")
        require(type(self.status) is str
                and (self.status == "proposal_only" or self.status in ZERO_LOSS_STATUSES),
                "invalid loss witness status")
        require(type(self.accepted_units) is int and 0 <= self.accepted_units <= self.event.requested,
                "invalid loss witness units")
        require((self.accepted_units > 0) == (self.status == "proposal_only"),
                "loss witness status contradicts units")


def propose_loss(snapshot: Snapshot, event: Event, witnessed: Mapping[str, Witness]) -> Witness:
    """Return an immutable loss proposal; C/D must perform admission and custody."""
    snapshot.validate()
    event.validate()
    if event.id in witnessed:
        previous = witnessed[event.id]
        require(type(previous) is Witness and previous.event == event, "loss event replay conflicts")
        previous.validate_replay()
        return previous
    if not snapshot.active:
        return Witness(event, 0, "away_or_paused")
    if event.bucket == "protected_stock" or event.material in {"smoked_meat", "rubber"}:
        return Witness(event, 0, "protected_material_or_storage")
    if event.danger == "spoilage" and event.material != "raw_meat":
        return Witness(event, 0, "spoilage_only_affects_raw_meat")
    total = snapshot.exposed_stock + snapshot.carried + snapshot.protected_stock
    free_total = max(0, total - snapshot.remaining_objective)
    # Lab assumes full reserve from exposed stock for the 3% denominator:
    # conservative until D/C define mixed custody allocation. Protect again
    # against total reserve after either bucket has been chosen.
    if event.bucket == "exposed_stock":
        free_stock = max(0, snapshot.exposed_stock - snapshot.remaining_objective)
        event_cap = free_stock * 3 // 100
    else:
        event_cap = snapshot.carried // 4
    session_left = max(0, snapshot.session_harvest * 5 // 100 - snapshot.session_losses)
    level_left = max(0, snapshot.level_bill * 25 // 1000 - snapshot.level_losses)
    allowed = min(event.requested, free_total, event_cap, session_left, level_left)
    return Witness(event, allowed, "proposal_only" if allowed else "caps_or_reserve_protect_all")
