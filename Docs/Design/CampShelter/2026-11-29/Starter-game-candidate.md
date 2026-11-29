# T11 starter shelter: optimized Godot import candidate

[Game candidate GLB](Havenline-T11-Starter-Shelter-Game.glb) · [Matched camera comparison](Havenline-T11-Starter-Shelter-Comparison.jpg) · [Master provenance](Starter-meshy-master.md)

This is a candidate 3D asset, not a gameplay installation or T11 approval. The Meshy master was not modified. No extra Meshy credits were spent. The asset is separate from the storehouse.

- Master: 1,136,772 triangles, 43,582,700 bytes. SHA-256 `fe5986cc8434dc0888e51a05c468ea10906212ef602a4ac0610766647f4b3ca9`.
- Candidate: 108,000 triangles (90.5% fewer), 12,305,800 bytes (71.8% smaller). SHA-256 `a554c8432f61795733d764da4a5ea32e95b9eeff16545a6bc8ee61a8c6876435`; Git blob `189cacdb40fd39cbb146de0ec6271adf5792f563`.
- The three embedded 2048 px base-color, packed metallic/roughness, and normal image payloads are byte-identical to the master. UV channel retained. Shape checked across five matched views.
- Godot 4.7.2 headless import and PackedScene instantiation passed in a disposable project: one MeshInstance3D, one surface, 108,000 triangles, and base-color, roughness and normal maps bound. No collision, interaction, Android frame-time or real-camp result is implied.

## Independent comparison

The 36k test introduced obvious localized diagonal shingle breaks. The 72k corner-normal transfer brought stronger ripples. The 108k version removed the worst breaks and kept the main snow, roof, hardware and sill shapes. The 180k test was visually close to 108k and did not justify the increased geometry. The 108k still has darker, rounder shingle shading than the untouched master at max zoom, especially on the rear slope. A no-decimation Blender round-trip rear control did not show the repeated halos; investigate the decimated roof's geometry/shading rather than increasing the whole mesh again.

Comparison uses the 13 m normal and 6.5 m max zoom spans and fixed camera angle from Level 1, on a matched Blender stage with a provisional 2.8 m shelter height. No shipping scale has been selected. Opposite side window and dim window/lantern remain master-to-reference concerns, separate from simplification. Do not deem this an Ultra-equivalent or 9.5/10 pass. Next: targeted roof refinement and exact scene art/collision plus installed visual and device review once the live recipe/site is bound.
