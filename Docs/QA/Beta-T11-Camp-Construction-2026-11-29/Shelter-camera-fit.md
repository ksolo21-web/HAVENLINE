# T11 shelter: Fold7 inner 2× camera diagnosis

[Placement rehearsal](Shelter-placement.md) · [Camera fit receipt](Shelter-camera-fit-receipt.json)

At the selected second-expansion-compatible site XZ (-3.5, 2.5), all 15 sampled near-door viewpoints on the emulated inner screen lack a pure fixed-angle translation that fits the player and exact projected shelter envelope without colliding with existing modeled HUD panels at 2×. Both standard and Large UI failed at the primary viewpoint. The cover at 2× and normal view at 1× fit in the recorded placement pass.

Changing only the objective panel rectangle to a **144 × 48 logical-pixel** tap target at its existing anchor makes the full envelope mathematically fit at 2× in both standard and Large UI at the primary approach, while keeping the counts and other modeled HUD panels. The proof changes a rectangle in a headless geometry test, not actual UI. It confirms the objective panel is the actionable constraint, not the master geometry or the camera zoom ratio itself. No actual accessibility input, motion, platform inset, occlusion, rendered performance or physical Fold7 result is implied. All 25 focused assertions passed; full runtime composition remains open.

Implement as a scoped shelter inspection/approach behavior, test access to the expanded objective and restore prior layout after exit or interruption. Do not hide objectives globally or change zoom limits. If actual interaction cannot preserve access and focus on the device, use the separate Camp Move inspection camera rather than degrading ordinary gameplay.

Catalogue handoff: canonical source is `Docs/Production/T11/FROZEN_SCOPE.md` and `TASK_PACKET.md`; PR #109 and the current Codex runtime do not supply a binding standalone shelter recipe. The historical prototype bills and visuals are not shipping assets. A test-only, unpriced setup may exercise preview, simulated committed starter presentation, rollback, and rejecting a reinforced transition when its matching art is unavailable; a genuine live purchase remains a T10 authority decision.
