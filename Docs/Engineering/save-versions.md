# Field save versions and recovery

The field journal uses SAVE_VERSION 18. PR #125 used v18 for the World 1 campaign level. The resource registry separately reserves v18 for Forge’s steel and frame inventory slots, and v19 for Anvil’s `settlement.equipment_level` and `post_l50_seconds`. The owners must reconcile that collision before another writer ships. Production registers one step, v17 to v18. The fake v19 step exists only in the migration test. [Resource registry](resource-registry.md)

## Wire compatibility

| Payload | File open | In-memory restore |
| --- | --- | --- |
| 1 | Loads the original compact inventory journal | Original five-key format |
| 2–16 | Preserves the exact input and starts a fresh profile | The legacy epoch decoder remains available for historical QA and imports. It distinguishes original, pre-salvage and pre-oil material sets. |
| 17 | Validates the old campaign range, preserves the original envelope in the backup and publishes v18 under the writer claim | Promotes the version and preserves the original inventory, paid order, stored quote, settlement and in-flight cargo. The target ledger validates conservation. |
| 18 | Loads earned campaign levels 1–10. Cold load and a no-op commit preserve the exact primary bytes. | Current ledger and settlement validation |
| Higher integer version | Returns `ERR_UNAVAILABLE` and `refused-newer`, including on attempted commit. Leaves primary and backup untouched. | Refused |

Each migration step declares its source, adjacent target, name, source validator and transformation. The registry runner operates on a deep copy and rejects discontinuities, backward edges and invalid results. The original v17 bytes remain in the backup at migration time. A real migration changes the version in the published envelope, so byte stability applies to subsequent commits and cold opens. [Migration registry](../../HavenlineLevel1/save_migrations.gd)

The fixture manifest records a source commit, authoring method, SHA-256 and expected file outcome for every version from 6 through 18. Versions 7–14 and 16 were emitted by the corresponding historical writer using its progression-test opening ledger. Version 15 reproduces lines 45–53 of the historical crude-oil test with its own writer and reader. The authoring test carries one earned fuel receipt through the old decoder. [Fixture manifest](../../HavenlineLevel1/tests/fixtures/save_versions/MANIFEST.json)

## Recovery and publication

| Outcome | Conditions and retained data |
| --- | --- |
| `loaded` | Verified current journal, or a successfully published migration. |
| `loaded-from-backup` | Cold open rejected the primary and validated the previous generation. The damaged input is preserved before atomic replacement. If all three captures contain distinct prior inputs, the verified backup opens read-only and the primary stays in place. |
| `reset-with-backup` | A pre-v17 staged journal, or an invalid cold primary with no usable backup. The original bytes are retained. The existing scene interprets `ERR_FILE_NOT_FOUND` as a fresh camp. Pre-v17 data also keeps the established `field-inventory-v1.pre-v17.json` backup. |
| `refused-newer` | A checksummed payload declares a later version. The store exposes an upgrade notice in `recovery_notice` and emits it in native diagnostics. The existing HUD uses its generic blocked-profile message. |

A missing primary is a fresh slot under the existing file contract. An active writer observing unexpected replacement reports an error and leaves the external file alone. Guard failures, I/O failures, competing writers and exhausted preservation capacity return errors without claiming a successful recovery. At capacity the store never discards the only copy of a fourth distinct damaged file to rotate the archive.

The native save directory is the project’s custom `user://world-one`. QA uses the marked disposable profile. Stages, `field-inventory-v1.bak` and `field-inventory-v1.corrupt-1.json` through `-3.json` stay on the same filesystem. The writer flushes and checks a staged envelope, copies and verifies the previous generation through a separate stage, renames the verified candidate over the primary, then verifies its published SHA-256. The first publication seeds the backup from its verified stage. Identical damaged bytes share one preservation slot.

The reader bounds both physical and uncompressed file sizes at 32 MiB, validates GCPF block lengths before decompression, checks UTF-8, rejects duplicate JSON members, verifies payload SHA-256 and calls the ledger’s conservation checks. Numeric values in modern payloads must be finite and within the exact integer range of the JSON binary64 representation.

The atomic-write test kills an actual child after its flushed stage passes read-back verification and before publication. A cold reader gets the previous primary and the next commit adopts the dead writer’s lock. This exercises process termination using the same publication sequence as Android. Device power-cut durability, including filesystem or hardware caches, requires device testing. [Atomic-write test](../../HavenlineLevel1/tests/qa_save_atomic_write.gd)
