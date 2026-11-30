# Character 1 Coat A v7 candidate: hand mesh fix (Loom, 2026-11-30)

Coat A is the player at 1.90 m in the Nov 26 bright-blue 18617 look with a belt, as Kaleb ruled on 2026-11-30. v7 = v6 (`../v6/`, candidate a3420d98, binding 3bb9260f) with **only the hands changed** so the contact-limited fist (`fist_cf`) passes Warden's tightened scorer.

## What changed in v7 (hands only)
- **Palm-side knuckle crease edge loops** at MCP/PIP/DIP of Index–Pinky (both hands). Hero 26,116 tris (+1,118 vs v6), 20,191 verts. Hero + 48 crowd = 433,924 tris ≤ 440,000.
- **Weights rebound:** new vertices take their parent edge's weights, crease vertices are smoothed, and one local R pinky fix (3 seam copies of one vertex). All 40 finger bones still drive the hands. No joint moves.
- **Hand UV relax + atlas re-bake:** free tools only (numpy/scipy/Pillow); no Meshy credits, no paid API.
- **fist_cf re-posed** on the new mesh, with finger spread and a 3-axis thumb (`poses.json` → `fist_cf`).
- **axemeshy_R grip re-run** on the new mesh with the same grip_test2 parameters (`props.json`, `SOCKET_OFFSETS.md`). The other three grips and the crate are unchanged and still pass.
- **Walk, run, idle:** `*_v7legs.glb` = the leg-checkpoint clips with the v7 mesh re-skinned. Animation channels, nodes and inverse bind matrices are byte-identical to the v6legs clips (`evidence/anim_identity_v7.json`). Foot/knee checks are identical to v6legs (`evidence/leg_check_*`): walk max slip L 2.5 / R 3.1 mm, run L 4.4 / R 3.2 mm. The run keeps its heel-then-ball roll ("no the run is natural so leave it").
- **Spec fixes** (`HAND_TEST_SPEC.md`): no 0.1 mm pre-existing deepening allowance; one stop rule with no exemption for new pairs; the v6 grid is 660 poses per finger; §4 renders at the real game camera (ortho size 13, offset (7,11,11)), close-ups labelled.

## Scores (Warden score_hands.py, local run on rigged_v7; `evidence/score_hands_v7_final_local.json`)
| Check | Left | Right |
|---|---|---|
| fist_cf | PASS: 0 new pairs, 0 rest pairs; UV p99 5.8 ≤ rest 6.2; pads T 0.4 / I 0.2 / M 0.4 / R 0.1 / P 0.6 mm | PASS: 0 new pairs, 1 rest pair → 0 posed (none deeper); UV p99 7.4 ≤ rest 7.6; pads T 0.4 / I 0.8 / M 0.6 / R 0.5 / P 0.4 mm |
| axe grip | PASS (pen 0, palm 0.2) | PASS (pen 0, palm 0.1, pads ≤ 0.8) |
| pickaxe grip | PASS (pen 0, palm 0.2) | PASS (pen 0, palm 0.0, pads ≤ 0.6) |
| crate | PASS (top 1.505, pen 0, palm 0.5) | PASS (pen 0, palm 0.4) |

Crate clearance (`HAND_TEST_SPEC.md` §4a): lowest head/neck vertex 1.494 m, but min head/neck-to-crate distance 117.9 mm; nose/mouth 89.5 mm above the crate top; crate face 63.8 mm in front of the chest (≥ 50 mm).

## Honest notes
- **Knuckle skin stretch.** In the closed fist, the hand edge-length ratio p99 is 2.19 (L) / 2.41 (R). That is information, not a floor. The UV p99 floor passes because the relax moves texels toward the knuckles.
- **Texel redistribution.** The UV relax re-spreads texels inside each hand island. To avoid overlapping other islands, 8 hand islands were uniformly scaled by 0.80–0.98, so linear texel density on those islands is up to 20% lower (area up to 36% lower). The atlas was re-baked for the hand islands only (changed px: base 188,940, metal/rough 27,720, normal 61,483; `evidence/atlas_rebake_v7.json`).
- **R pinky weight fix.** Vertices 8357–8359 (one welded vertex) have RightHandPinky1 raised to 0.5. This removed the last Pinky1 crease pair.
- **The fist is contact-limited.** Fingers stop at first contact, as Kaleb ruled. It is not a full wrap.
- **Crowd LOD is unchanged (v6).** The crowd hands do not have the new loops. Crowd leg fix, crowd UVs and the hero VRAM blotches (1.456%) stay in the paused cleanup task.

## Renders (on the box, not in the repo)
`/home/box/havenline-private/c1-handmesh-2026-11-30/media/`, with sha256 values in `manifest.json` → `renders_off_repo`. Default VRAM import.
- Before/after fist: `v6_fist_cf_*` vs `v7_fist_cf_*`, including `_game13` (game camera) and `_closeup_gamedir` / `_closeup_palmside` (close-ups).
- Crate: `v7_crate_game13`, `v7_crate_game6p5_maxzoom`, `v7_crate_front_closeup`, `v7_crate_side_closeup`.
- Grips: `v7_grip_<prop>_game13` and `_closeup_gamedir`.

At the game camera (size 13) the hand is a few pixels; finger detail is visible only in the close-ups.

## Rollback
v6: candidate a3420d98, binding 3bb9260f, hero `c1_coatA_mobile_rigged_v6.glb` sha256 40372abd30cef9b323fc73f35d26a7ff1b06fdffce2eeece0da5ccd466e398cd (`manifest.json` → `rollback`). v6 is kept untouched in `../v6/`.

## Known look gaps vs the Nov 26 18617 design (SEPARATE later task)
- Hip pouch.
- Cream cuffs.
- Stronger orange trim.
- Closed smile.
- White glasses temples.
