# T11 read-only preview evidence
No native build button, shipping recipe, production binding, runtime payment, or save write is enabled by this probe. It runs the active Level1 scene with world processing disabled, using a copy of the marked synthetic fully paid conveyor fixture. Stock is seeded ephemerally for three equal-total comparisons and transferred in memory by the active native `Inventory.deposit`. The corresponding historical T10 preview is called on a projection of only the native stored stocks. The negative control intentionally projects combined carried and stored stocks to prove the comparison can catch wrongful affordability.

## Inputs
- Branch candidate `ee5fe880c98ff830e9152e191f4b8c70c34e4014`; Level1 tree `65e330d8f14accd3f2f488e6e99f50415285ff8e`. The 797 non-test tracked runtime blobs were compared to exact Git object hashes before staging into a private copy. Generated importer companions and cache from the already imported scene staging are local support files, not tracked source.
- The historical preview implementation `HavenlineGodot/scripts/world_transform.gd` is Git blob `2a500a85b62b2af0a77f29b70df6b08aeb0aa8b5`, SHA256 `398e7c0d077eb3173f90f2b78f7028dc7da97f39e483ae0a1310bdf06bd32d1c`.
- The explicit historical fixture catalogue `HavenlineGodot/data/world_transform_recipes.json` is Git blob `6f5150f1149c9079d38ab38a5d4a01348d2e3969`, SHA256 `8df501e4f9bc58719b04494288baf5824c2791255e87f9d022b177a281aa1029`. Its `framework_anchor_seed_to_foundation` lineage is marked prebuild-only, **not a shelter price**.
- Paid fixture SHA256 `dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e`. The runner rejects anything else and creates a newly marked directory under `/tmp` with its own XDG paths.

## Reproduce
In a disposable, already imported copy of the pinned Level1 tree, place the probe in `qa_t11_parity/t11_stored_preview_parity.gd` (relative to the project root) and copy the two pinned historical files as `qa_t11_parity/historical_world_transform.gd` and `qa_t11_parity/historical_world_transform_recipes.json`. Set `T11_PARITY_PROJECT` to that copy and `T11_PAID_FIXTURE` to the exact synthetic fixture, then run `bash run-parity.sh`. Use Godot 4.7.2 headless.

## Observed result
36/36 passed, no script errors or warnings. All three cases had the same historical bundle total: 8 wood and 4 stone.

| In-memory stock | True stored-only preview |
|---|---|
| 8 wood and 4 stone carried, none stored | Insufficient: 8 wood and 4 stone |
| Wood deposited through the native inventory API, stone still carried | Insufficient: 4 stone |
| Both deposited through the native inventory API | Eligible |

Each case returned the same result across nine calls, without touching inventory, layout, the native field save journal, historical prepared intents or receipts, or target state. The merged-stock negative control produced an incorrect early eligibility result exactly as expected. No staged or primary file changed; the fixture remained byte-identical through shutdown. This proves the explicitly selected storage projection only. It does not certify spend, crash/retry, live transitions, current shelter costs, or end-to-end T11.
