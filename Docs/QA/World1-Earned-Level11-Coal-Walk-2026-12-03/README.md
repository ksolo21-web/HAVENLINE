# Earned Level 11: native walking route and loaded gate return

Exact #142 merge `2bd2f5eff37d2971fa5fa4f118c54b29ce9ecd78`, previously earned, zero-coal Level 11 QA journal `5624a48de4a17141838f335875b431339b9a86d5272adb3c1454dcf12a38a597`. 45 explicit checks passed across two fresh Godot 4.7.2 launches, without diagnostics.

- Native player movement with QA steering and terrain/collider checks ran 134.36 m from the south gate's outside approach to the streamed coal bank. The starting position was staged at the gate, not the normal spawn.
- Three native harvests and pickups collected 27 coal (the bill asks for 21). As in the earlier witness, the harness stages the final approach and local pickup positions and advances harvest time. It does not attest to the look of swings or pickup animation.
- Loaded return used movement the whole way: 133.22 m to the gate, through the actual automatic gate and via the camp walking path to the storehouse apron. Total outward plus loaded movement to the apron: 277.02 m in 2,678 fixed movement ticks. This is a quiet route and not a wall-clock or normal playthrough estimate; live enemy AI, worker traffic, and raid pressure were not run. The preliminary route-only setup left a moving flag set and did not unload; the final route comes to a natural stop and uses live receiver/parcel functions.
- All 27 landed, the journal preserved the total, and a second process cold-reopened exactly 27 banked coal. Neither coal payments nor a finished smokehouse are wired into this revision.

Run the adjacent QA script like the earlier [coal witness](https://github.com/ksolo21-web/HAVENLINE/tree/07b4e203af2ffb4dfc3ea9794d2624ecb30cdc30/Docs/QA/World1-Earned-Level11-Coal-2026-12-03), including marked disposable journal copy, temporary XDG directories and `--coal-cold` for the second launch. The current runtime route is not proof of the proposed #144 layout, Fold7 gameplay, or full Level 11. No production files changed.
