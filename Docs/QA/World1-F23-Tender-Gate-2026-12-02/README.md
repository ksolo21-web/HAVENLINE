# F23: scratch tender-gate proof

The [F23 offer boundary witness](https://github.com/ksolo21-web/HAVENLINE/tree/1c358c77f0aa9f0ad6afd2fc6fb9b62b6b530c37/Docs/QA/World1-F23-Offer-Boundary-2026-12-02) reproduced four early charges. This scratch overlay adds level thresholds at the shared offer check in the same source. It does not change a bill, payment order, snapshot validator, or ownership logic.

- All four early deposits at L1 were refused without debiting carried, stored, or worker stock. Tower and drill accepted normal tender at L2. Both vehicles remained gated before L27, and the garage still had to be paid before the truck.
- Old L1 snapshots written with the unmodified code still restored. An owned truck did not produce a second offer; an older three-wood truck deposit and standard quote stayed intact. This proposed policy freezes incomplete early deposits until the new unlock, rather than refunding or replacing them. When re-exposed, the remaining price was unchanged.
- Godot 4.7.2: fixture writer 12/12, separately launched scratch reader/test 31/31. L2, L26 and L27 are staged in the isolated component, not reached through gameplay. This does not prove actual Continue, a cold game-profile reopen, raid arming, saved L27, UI offers, or a loader. The earlier code still caps its supported save levels at L10. No production changes.

Reproduce using the minimal project and exact #125 + published exit-overlay dependencies in the boundary witness. Save `gate_probe.gd` to that scratch project. Run it before applying the patch with `-- --seed-legacy` to generate disposable JSON fixtures. Apply `gate-overlay.patch` and run the same script without that argument in a separate Godot process. `results.json` binds test and fixture hashes.
