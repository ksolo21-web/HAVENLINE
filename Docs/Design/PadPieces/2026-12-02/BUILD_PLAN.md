# L2-L5 pad pieces: build plan (Loom, 2026-12-02 ET)

Off-repo. Baselines: spec `18f8dc3b9` (rev 4.5), Level1 assets `dd4b1a17b` (= 301f835a bytes), ports `be7754b0`, main `172d3b56`. Dimensions are the rows in `/workspace/havenline-design/loom-l2-l10-footprints.json`.

## What changed since the brief
- Spec tip moved 26c75d0b -> 18f8dc3b9; rev 6 list dab2daa4 -> eda2e86a (T85 rev 7, truck to L27). Neither changes L2-L5 pieces.
- The repo's remote-tracking refs were stale (clone only fetched main). Re-fetched with an explicit refspec; SHAs above are current.

## Approach (all 8 pieces)
Each piece is ONE static GLB, one material per source texture (reuse the kit JPGs, no new textures), authored in Blender 4.2 headless from the existing kit unit meshes (wood.glb, stone.glb, finished_planks.glb, dressed_block.glb, cargo_crate.glb) at game-scale, arranged in a counted stack with +/-1 cm jitter, hidden faces removed, then decimated to the tri target. Floor-centre origin, +Y up, front = +Z. Files in /home/box/havenline-private/l2-l5-pads-2026-12-02/ (not in the repo). Repo gets only the generator script + manifest (sha256, tris, bounds), no binaries.

| Pad | Piece | W x D x H (m) | Units | Raw tris | Target tris |
|---|---|---|---|---|---|
| L2 | log_stack_storehouse | 1.59 x 0.83 x 1.05 | 18 wood bundles (2,106 each) | 37.9k | 1.2-2.0k |
| L2 | stone_pile_quarry_path | 1.20 x 0.94 x 0.78 | 27 stones (990) | 26.7k | 0.9-1.5k |
| L3 | meat_drying_rack | 2.46 x 1.03 x 1.79 | rack frame + 10 meat | 7.4k + 9.2k | 2.0-3.0k |
| L3 | hearth_firewood_ring (270 deg arc) | 3.14 dia x 0.70 | ~16 wood bundles | 33.7k | 1.5-2.4k |
| L4 | plank_stack_saw | 1.44 x 0.98 x 0.71 | 72 planks (160) | 11.5k | 0.9-1.5k |
| L4 | block_stack_drill | 1.17 x 0.80 x 0.78 | 36 blocks (32) | 1.2k | <= 1.2k as is |
| L5 | palisade_reinforcement_south | 3.80 x 0.40 x 1.74 | new braces + stakes | n/a | 2.0-3.0k |
| L5 | cargo_crate_stack | 1.76 x 1.30 x 0.90 | 8 crates (9,204) | 73.6k | 2.0-3.0k |

Scale check: every piece is rendered next to the 1.90 m C1 silhouette (a 1.90 m box) in the evidence frames. Budget: pieces sit under the 2-3k per-piece rule (Forge) and PERFORMANCE_BUDGETS.json soft limits (650 draw calls, 2M visible tris); one material per piece adds <= 1 draw call each, <= 8 total.

## Order
Day 1 (today, share-limited): footprint sheet, this plan, then L2 pair (log stack, stone pile).
Day 2: L4 pair (cheapest) then L3 pair. Day 3: L5 pair. Due Dec 11; aim well before.

## Evidence for Warden (per set)
Candidate = commit SHA of the generator + manifest on art/l2-l5-pads-2026-12-02 (fast-forward only). Evidence in /workspace/havenline-audit/evidence/<candidate-sha>/: one game-camera render per piece (ortho 13, cover 83.1 px/m) with the C1 1.90 m scale figure, a bounds/tris/material report JSON, sha256 of each GLB in the committed manifest. Samples by script, one render per piece.

## Open flags (need an answer, none block the L2 pair)
1. hearth_firewood_ring as 270 deg arc (buy-pad overlap). 2. Display LOD of reused units is required (raw crates 9.2k, palisade 14.7k). 3. Positions are TBD: no quarry/north-path/yard nodes exist.

## Status 2026-12-02 (L3 pass)
- BUILT (6 of 8): L2 pair (carried forward from 03f0dbe0), L4 pair v2 (block running bond + mortar gaps; plank irregular offsets), L3 pair (meat_drying_rack, hearth_firewood_ring). See MANIFEST.json for tris, bounds, sha256.
- Log stack: 1.59 x 0.66 x 1.01, 1,728 tris (unchanged this pass).
- Stone pile: 1.20 x 0.94 x 0.70, 1,400 tris (unchanged this pass).
- Plank stack v2: 1.49 x 1.01 x 0.71, 864 tris.
- Block stack v2: 1.41 x 0.85 x 0.82, 1,476 tris. Running bond so it does not read as a grey monolith at game distance.
- Meat drying rack: 2.88 x 0.90 x 0.76, 1,345 tris, two kit materials. Beam ~0.64 m (kit is a rod stand).
- Firewood ring: 3.03 x 2.53 x 0.64, 1,440 tris, 270 deg open to +Z, NW cut-back for the remeshed storehouse, origin at the hearth.
- Remaining: L5 pair only. Stop after L3 as briefed.
- Compass pose_world values are on the footprint sheet and are provisional until Warden gates the layout spec.
- Godot evidence uses field_snow.gdshader (reveal=0) + capture_gallery lighting in a cheap harness, not the live Level 1 scene.
