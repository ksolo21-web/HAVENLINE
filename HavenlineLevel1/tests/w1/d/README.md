# World 1 Lane D: inert stock-custody fixture

This is a test-only ledger model, not a live network, save codec, or authorization source. Nothing loads it from a gameplay scene. It projects a single approved source and receiver with stable operation IDs and derives balances from lot states. An operation's resource and quantity cannot change, and a credited or canceled operation cannot reenter transit. Full/blocked intake leaves stock in transit. An authorized fixture cancellation returns the lot to the source. There is no placement permission or side effect beyond this fixture.

## Run

Use Godot 4.7.2 with an isolated XDG profile. The scripts are standalone and can be copied into identical paths under a minimal test project when the full game's assets are unavailable.

```sh
godot --headless --audio-driver Dummy --path HavenlineLevel1 \
  --script res://tests/w1/d/test_custody_fixture.gd
```

The test's 70-unit receiver capacity and inventory are arbitrary test values, not proposed World 1 capacities. The 60-unit lot checks accounting and single-operation batching, not visible transfer duration. The checkpoint exercises typed Variant bytes and fresh-model restoration, not a cold Android launch. Checkpoint validation detects malformed shape/stock bounds but cannot verify authority or prevent replay of a stale signed server revision. Do not deserialize untrusted network bytes as arbitrary objects or attach this fixture to a player save.

The separate two-process disk round-trip uses a fresh profile and refuses to overwrite an existing test checkpoint:

```sh
profile=$(mktemp -d)
export XDG_CONFIG_HOME="$profile/config" XDG_DATA_HOME="$profile/data" XDG_CACHE_HOME="$profile/cache"
for mode in write read; do
  godot --headless --audio-driver Dummy --path HavenlineLevel1 \
    --script res://tests/w1/d/test_custody_cold.gd -- "--$mode" || exit
done
```

This only restarts a desktop fixture. It does not verify the production camp save, Android lifecycle, packaging, or the server's accepted revision.

## Follow-up gates

- Forge/Lane C: trusted receipt and accepted save revision before applying any live stock transition. Lane A: reviewed registration and native progress contracts.
- Compass/Loom: authorize real port/capacity and anchor data; no art-derived guessed coordinates. Work on geometry, ownership and receipts proceeds independently in fixtures.
- Warden: native play/restart, failed stock writes and disconnections, normal-camera transfer of 50+ at reference cadence, clearance and controls, four physical Fold7/Flip7 screen states, and independent acceptance at 9.5/10 or better. None certified by this test.

## Source-audit companion

`python tools/havenline/w1camp/check_camp_contract.py /path/to/unpacked/w1-data-packs` reads the exact pinned manifest and verifies the specific inputs before checking design joins. No canonical data is copied into Lane D. Its directional constraints are LEFT receipt-bound intake, FRONT-LEFT dispatch, isolated RIGHT fuel, solid rear, clear central public aisle, and LEFT-only tier-five hoist. The clearance contract's 2.12 m door, 1.40 m aisle and 1.026 m interaction gap are distinct. The project brief's approved 5.0 × 4.5 m T1 anchor and 0.56/0.66/0.62 m belt clear/outer/opening × 0.45 m height still require exact mesh, route and collider verification. They are not coordinates or later-shell measurements.

No native ports, triggers, dimension values, test registries or workflow gates changed. Review each direction against player, carried lot, worker, camera and verified art separately. The L27 garage/truck eligibility hold is recorded in the Lane D hot-file request for A/Forge.

## Mock accepted-receipt projection

Run `godot --headless --audio-driver Dummy --path HavenlineLevel1 --script res://tests/w1/d/test_receipt_projection_fixture.gd` with an isolated profile. The test supplies its own immutable fake accepted stream and monotonic revision policy. That oracle is a fixture stand-in, not real receipt verification or a proposed Forge protocol. A flag claimed by the caller never passes the fake oracle. The checks model held partial/out-of-order/duplicate receipts and discriminated paid scopes, not real debits, accepted save migration or authorization. Production still needs the approved Lane A/C receipts and native evidence.
