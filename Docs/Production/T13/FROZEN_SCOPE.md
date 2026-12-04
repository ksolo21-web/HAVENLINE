# T13 — Progressive Difficulty & spend-blind Challenge Director — Frozen Preparation Scope

**Preparation status:** PREPARED_GOVERNANCE_ONLY  
**Authoritative runtime status:** LOCKED  
**Forward preparation baseline:** `codex/havenline-sequential-task-01` @ `6db1207b2b8725cb4591d4a55670aa48eeb2c3fb`  

## Required outcome
- Implement deterministic progressive difficulty driven by approved World 1 progression state and gameplay-performance signals. World 1 is `world_id` plus local levels 1–50. PR #152 places this director in World 1, with raids spanning local levels 2–50. Worlds 2–10 keep their own later 50-level record sets and are outside this World 1 span.
- Normal-player difficulty is spend-blind: purchase history, premium balance, VIP, store activity, and spend-derived signals are forbidden inputs.
- Preserve the explicit owner-only GM_CHALLENGE policy path, isolated from normal-player fairness/analytics.
- Provide bounded escalation, recovery/de-escalation, anti-spike rules, deterministic replay tests, and readable feedback.

## Explicit exclusions
- No billing, store, entitlement, VIP implementation, LiveOps scheduling, telemetry backend, or T21 hostiles/weapon progression.
- No runtime activation until T12 is APPROVED and integrated.

## Acceptance floor
Universal G1–G14 gates apply where relevant; every mandatory reviewed dimension must be strictly >9.0 unrounded, target 10/10, with zero unresolved mandatory defects and exact-source evidence.

## Non-disruption
Preparation owns no active runtime path yet, changes no upstream task state, does not self-approve production, and cannot integrate itself.

## Changelog
- 2026-12-04: Replaced the Level 1–100 progression span with World 1 local levels 1–50 (raids L2–L50). Follows PR #152.
