# Character 1 Coat A v6 candidate (Loom, 2026-11-30)

Coat A is the player at 1.90 m in the Nov 26 bright-blue 18617 look with a belt, as Kaleb ruled on 2026-11-30. Built on leg checkpoint `bc56c9f9` (`../legs-v6/`).

## What's in v6
- **Walk, run, idle:** the leg-checkpoint clips, byte-identical (`*_v6legs.glb`: ba2e5e1f / fdc30f22 / 9c5917e3, on the box, listed in `manifest.json`).
  - Bent knee at strike, foot slide ≤ 5 mm.
  - The run keeps its heel-then-ball roll. Kaleb, 2026-11-30: "no the run is natural so leave it".
- **Crate (`crate2h_v5b`, prop `crate`):**
  - Top at 1.505 m (window 1.465–1.535).
  - Palms on the end walls against the real crate mesh: Left 0.5 mm, Right 0.4 mm; 0 mm penetration.
  - The crate's world transform is unchanged from the IK solve. Only the hand/thumb rotations were refined, and `rel` was re-derived.
- **Grips on the unmodified Meshy axe and pickaxe at Compass's uniform scales** (axe 0.446644, pickaxe 0.515017):
  - 0 mm penetration, palm 0.0–0.2 mm, every pad ≤ 0.8 mm, for each holding hand.
  - See `HAND_TEST_SPEC.md` §3.
- **Socket offsets for Forge:** `SOCKET_OFFSETS.md` / `socket_offsets.json`. They apply to carry/gather AND the orbit attack (same tool size everywhere).
- **Removed:**
  - `axe-thin-grip.glb` (git rm; history kept).
  - The old 0.747-scale grip evidence.
  - The v4-mobile README is reverted (identical to 38725d26).
  - No binaries are in this folder; media stays on the box.

## Known FAILs / open items
1. **fist_cf fails the policy floors** (HAND_TEST_SPEC §2a). On this hand mesh, no finger can reach palm contact (≤ 1 mm) while keeping UV stretch p99 ≤ rest. Most fingers also self-intersect at the crease first. Passing needs a hand mesh/UV change. It is not waived.
2. **Each grip entry seats one hand.** score_hands.py also scores the other hand, which reports `palm gap None`.
3. **Crowd LOD walk/run** do not have the leg fix yet. That is cleanup, queue step 4, together with crowd UVs and VRAM.

## Naturalness at the game camera (honest read)
Close-ups were rendered at the game camera direction (offset 7, 11, 11, orthographic), zoomed, plus 1× size 6.5 frames. They are on the box at `/home/box/havenline-private/c1-v6-candidate-media/grip_renders_v6/`.

- **Close-up:** the palm sits on the handle and the fingers hook over it and stop at contact. The handles are as wide as the hand is long, so this reads as a hand clamped on a thick club, not a wrapped grip. That is acceptable for the stylized look, but it is not a fully natural grip.
- **1× game camera:** the hand is about 10 px. The tool reads as held, and finger detail is not visible.
- The arms are in bind pose in these frames. Chop/mine/carry arm animation is not part of v6.

## Known look gaps vs the Nov 26 18617 design (SEPARATE later task, not done in v6)
- Hip pouch.
- Cream cuffs.
- Stronger orange trim.
- Closed smile.
- White glasses temples.
