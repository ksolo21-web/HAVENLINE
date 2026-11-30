# T12 interrupted garage unload: rollback, retry, and restart

**Scope:** Native Level 1 gameplay on exact source `cec9ec89096b4e2bfb7494456f6b4a0c06da8980` (Level 1 tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`). This is evidence for the first vehicle-delivery milestone, not a new unlock placement, a fuel test, or a T12 completion claim.

## Procedure

1. Start from the same earned disposable profile used for the [first delivery](../First-truck-delivery/T12-FIRST-TRUCK-DELIVERY.md), SHA-256 `f1fd30fc87cc05283562110078d3d892171bd097c01f7429d63de9b9f5571770`. Use normal touch controls and native harvest collisions; no teleport, no injected cargo.
2. On entering the parking bay below the native unload threshold, fire the native application-pause checkpoint while stationary. Confirm the save contains the exact parked cargo and unchanged warehouse balances.
3. Hold the real field-save interprocess lock in the disposable directory and allow the normal unload timer to fire. Observe rollback and unchanged save bytes. Remove the test lock. No simulated debit or context replacement.
4. Launch a fresh process against the exact denied-unload save. Before unloading, verify the restored parking state, cargo, and warehouse. Wait for native automatic retry and a single event, then continue waiting to catch duplicates. Relaunch separately to confirm the credited balances persist and the truck is empty.

## Expected conservation and observed stock
 
**20/20 checks passed across three fresh processes** (13 denial, 5 retry, 2 final reopen).

| Resource | Aboard at dock | Before | After one successful retry |
|---|---:|---:|---:|
| Wood | 13 | 2 | 15 |
| Stone | 9 | 0 | 9 |
| Meat | 2 | 23 | 25 |

The failed attempt must not emit an unload event. The retry must not require gathering again or pressing an extra control. The harness uses native field logic with a deliberately copied v14 profile and fixed simulation timing, not a physical device. It does not certify recovery from a hard power cut at every filesystem operation, fuel behavior, physical performance, or the whole progression plan.

[Harness](delivery.gd) · [Runner](delivery.sh) · [Machine-readable results](results.jsonl)
