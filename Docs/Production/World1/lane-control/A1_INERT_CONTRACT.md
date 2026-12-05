# World 1 A1: inert input and registry contract (v1)

This is an isolated draft. It does not register L11, add an offer, run an adapter,
change saves, add HUD slots to the player-facing scene, or authorize activation.
A1 only records the seam and a deterministic receipt index. A2 owns the compiler,
scoped receipts, migration, and acceptance of the levels. This index uses a raw
item ID only within its World 1 / ordinal row; it is never a live ledger key.

- Draft integrator target: `codex/w1-first-pass-2026-12-05`.
  Approved historical fork `4edcae364d274015c58a9869360fdbd993b67840`; current direct
  descendant and actual parent `faa727d45d1f0af2ef4ee234cc59f960b133d5a0`.
- Immutable authoring data pin: `c7749caf08782ef60b9bf2b00eb3a3816e540236`.
  The late-level projection preserves exact level identities, raw item IDs,
  kinds, order and integer material bills. It omits source prose, fixtures and
  unapproved systems. There are 40 late levels and 979 rows here; the approved
  combined authoring inventory has 1,014 rows including L1–10.
- Existing `Data/levels` and native Godot levels are unchanged. L1–10 sidecar,
  alias policies, resource pricing, assets, tests' support inputs and private
  material are not copied to the game or encoded as new authority.
- The only active system is the existing baseline representation; no callbacks
  run. Fixture-only IDs are `world1.combat`, `world1.online`, `world1.camp`.
  Integration requires a reviewed versioned allowlist. A owns shell, registry,
  input focus and generic save-version dispatch; other lanes own their local
  behavior, not these shared entrypoints. No tests' paths are runnable from v1
  metadata. Save and HUD rows are metadata only.
- Acknowledged original guard outcomes: 31/31 pinned baseline, 25/31 authoring
  draft, 24/31 projection using original gates. A1 does not suppress those holds.

## Verification

With the original approved archive (not tracked in this public repo):
```sh
python tools/havenline/w1data/a1_import.py /path/to/approved.zip --check Data/world1/a1_receipt_index.json
godot --headless --path HavenlineLevel1 --script res://tests/w1/a/qa_a1_registry.gd
godot --headless --path HavenlineLevel1 --script res://tests/w1/a/qa_a1_native_parity.gd
```

Check the ZIP digest before any unpacking or validator execution. The wrapper
then checks the manifest digest, invokes the original offline validators and
requires byte-identical projection. An altered archive must be rejected before
validation. Hosted full archive validation requires a reviewed way to supply
the exact approved ZIP; this draft does not distribute it to CI or change
workflows. The existing hosted runner picks up the two exact A1 suite paths
without recursive discovery, plus the Python pinned-input/index assertions.
No existing suites, scope, or release gates are removed or weakened.
