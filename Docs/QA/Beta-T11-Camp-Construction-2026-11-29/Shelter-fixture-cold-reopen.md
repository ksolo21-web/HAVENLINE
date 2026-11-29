# T11 shelter fixture: cold-process receipt rehearsal

This test adds a real **QA-only file boundary** to the authored starter shelter rehearsal. Three separate Godot processes all boot the actual Level 1 scene from one marked, disposable profile. The first seeds a test camp; the next two reload that camp without re-purchasing its offers. Only the tester reads or writes the dedicated `qa-t11-shelter-receipt-v1.*` files.

| Process | Receipt boundary | Presentation result |
| --- | --- | --- |
| `interrupt` | Write, flush, close, and verify a complete staged file. Exit before the stage-to-primary rename. | Pending authored shelter tint, no installed variant, no completion event. |
| `retry` | Cold load sees the abandoned stage but ignores it. The new generation atomically promotes its exact verified file to the primary. | No installed shell on startup. Only the primary permits one completion, and a repeat acceptance fires nothing. |
| `reopen` | Another cold process verifies the exact primary; no stage remains. | Original authored materials return with no replayed reveal and no second submission. |

The verified anchor is the [exact starter GLB](../../Design/CampShelter/2026-11-29/Havenline-T11-Starter-Shelter-Detail.glb) at `(-3.5, 2.5)` in the paid fixture with eight conveyor routes. Each process compares native save bytes, inventory and layout before and after exercising its receipt path; subsequent processes also compare the native save hash before and after scene startup. The receipt binds the explicit test marker, site, starter tier, art hash and a small allowed generation. Noncanonical, oversized, mismatched checksum and symlink cases do not become an accepted primary. SHA here is an integrity check, not an authenticated settlement receipt.

**Executed:** Godot 4.7.2 headless, 37/37 checks across three distinct process IDs. See the [exact-source receipt](Shelter-fixture-cold-reopen-receipt.json).

## Reproduce

From repo root, with an already imported Level 1 project:

```sh
set -e
profile=$(mktemp -d /tmp/havenline-l1-v3-t11-cold-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
export XDG_CONFIG_HOME="$profile/xdg" XDG_CACHE_HOME="$profile/xdg" XDG_DATA_HOME="$profile/xdg"
for mode in interrupt retry reopen; do
  godot4 --headless --fixed-fps 60 --path HavenlineLevel1 \
    --script res://tests/qa_t11_shelter_cold_receipt.gd -- \
    "--l1-disposable-profile=$profile" "--t11-fixture-receipt-mode=$mode"
done
```

This simulates interruption at a deliberate source boundary, not sudden power loss or a failed device filesystem. It does not add a real shelter purchase or T10 integration, prove durable live economy behavior, alter production files, prescribe prices, score rendered visuals, or certify real-device performance.
