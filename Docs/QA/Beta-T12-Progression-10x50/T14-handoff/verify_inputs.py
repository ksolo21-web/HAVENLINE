"""Offline receipt verifier for a T12->T14 handoff, not an adapter or migrator."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

INPUT_SHA = {
    "archived_earned": "03105eae65f5643b6220c5431137862024b4b9cfff9b1f2c9930ce43d75d09d9",
    "archived_no_continue": "c9e35ff2deb189baf63066f59e801d66272307feb6508d683299f297a0965499",
    "retained_legacy": "53f5aa77e8430981377b0dfbae652fa7138b3ffe095c57710b0e2c28bc21f277",
    "current_earned": "3242d9fe1e9ba2d36a0a2570d273754369ee3d850c0bcc0cc8b77c596371b6c8",
}
NATIVE_EXPECTED = {
    "archived_earned": (6, 2, None),
    "archived_no_continue": (6, 1, None),
    "retained_legacy": (14, 2, True),
    "current_earned": (14, 2, False),
}
CONSUMER_BLOB = "46d8c6c265f7c17922ec9fdc8a9c52ef924b0882"
OWNER_PLAN = "dc14be6be6093851355d79ef095fd5a1de72520b9fbdf65d9cf4ce89422a6fa1"
ALLOWED_T14 = ["progression_snapshot", "completed_level_ids", "completed_milestone_ids"]
NEW_PAID = {"camp_cooker", "saw_bench", "quarry_drill"}
RECEIPTS = ("worker_deliveries","worker_receipts","processed_wood","processed_stone","owl_hits","served","cooked","worker_supply")

def digest(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()

def blob_id(raw: bytes) -> str:
    return hashlib.sha1(f"blob {len(raw)}\0".encode()+raw).hexdigest()

def parse_packet(raw: bytes) -> dict:
    wrapper = json.loads(raw)
    if type(wrapper) is not dict or type(wrapper.get("format")) is not int or wrapper["format"] != 1:
        raise ValueError("unexpected native envelope")
    payload = wrapper.get("payload")
    if type(payload) is not str or wrapper.get("sha256") != digest(payload.encode()):
        raise ValueError("native payload checksum mismatch")
    decoded = json.loads(payload)
    if type(decoded) is not dict:
        raise ValueError("native payload is not an object")
    return decoded

def classify(known_case: str, raw: bytes) -> dict:
    expected_digest = INPUT_SHA.get(known_case)
    if expected_digest is None or digest(raw) != expected_digest:
        raise ValueError("input differs from exact captured witness; re-review before adding evidence")
    evidence = parse_packet(raw)
    version, level, marker = NATIVE_EXPECTED[known_case]
    settlement = evidence["settlement"]
    if (type(evidence["version"]) is not int or type(settlement["level"]) is not int or
        evidence["version"] != version or settlement["level"] != level or
        evidence.get("legacy_level2") is not marker or
        (version == 6 and "legacy_level2" in evidence)):
        raise ValueError("native witness identity mismatch")
    observed_purchases = NEW_PAID.intersection(evidence["build_order"])
    if observed_purchases != (NEW_PAID if known_case == "current_earned" else set()):
        raise ValueError("new-era machine permissions differ from tested case")
    return evidence

def prepare(owner_bytes: bytes, consumer_bytes: bytes, captures: dict[str, bytes]) -> dict:
    if digest(owner_bytes) != OWNER_PLAN:
        raise ValueError("owner topology pin changed")
    if blob_id(consumer_bytes) != CONSUMER_BLOB:
        raise ValueError("prepared downstream consumer pin changed")
    owner = json.loads(owner_bytes)
    if (owner["world_count"], owner["levels_per_world"]) != (10, 50):
        raise ValueError("plan topology mismatch")
    if owner["identity_proposal"]["concrete_new_save_id_namespace"] != "PENDING_T12_T14_RECONCILIATION":
        raise ValueError("identity decision changed; supersede this handoff")
    consumers = json.loads(consumer_bytes)
    if consumers["consumers"]["T14"]["may_read"] != ALLOWED_T14:
        raise ValueError("T14 handoff changed; reconcile ownership first")
    if set(captures) != set(NATIVE_EXPECTED):
        raise ValueError("the four distinct witness inputs are required")
    data = {k: classify(k, captures[k]) for k in NATIVE_EXPECTED}
    a, b = data["archived_earned"], data["retained_legacy"]
    if a["build_order"] != b["build_order"] or any(a["settlement"][k]!=b["settlement"][k] for k in RECEIPTS):
        raise ValueError("receipt or earned purchase drift across observed native migration")
    j = b["settlement"]
    if not (j["house_cash"] == j["served"] == 1 and
            j["pocket_cash"] == j["market"]["worker_cash"] == j["market"]["counter_cash"] == 0):
        raise ValueError("previous sale was not retained exactly once")
    return {
        "status": "EVIDENCE_ONLY_HOLD_CAMPAIGN_MAPPING",
        "t14_consumer_reads_after_reconciliation": ALLOWED_T14,
        "world_structure": {"worlds": 10, "levels_per_world": 50, "initial_world": 1},
        "native_preview_witnesses": {k: {"native_payload_version":v[0], "native_trial_level":v[1],
            "legacy_preview_flag":v[2], "input_sha256":INPUT_SHA[k]} for k,v in NATIVE_EXPECTED.items()},
        "separately_observed_native_behavior": "old earned Level 2 retained; old unused Continue did not unlock",
        "campaign_snapshot_emitted": False,
        "campaign_level_id_mapped": False,
        "authoritative_gate_advanced": False,
    }

def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("owner_contract",type=Path)
    p.add_argument("prepared_consumer",type=Path)
    for case in NATIVE_EXPECTED:
        p.add_argument(case,type=Path)
    a = p.parse_args()
    print(json.dumps(prepare(a.owner_contract.read_bytes(),a.prepared_consumer.read_bytes(),
                             {k:getattr(a,k).read_bytes() for k in NATIVE_EXPECTED}),indent=2))

if __name__ == "__main__":
    main()
