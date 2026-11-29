# T11 reinforced shelter: seated-bearing and lapped-eave variant

This review-only variant follows the independent 9.2/10 repair findings. Starter model SHA-256 remains 78e8483453aabff0a2321a85bf27c00106268133cbc82642f993fb0259c17151. No scope change to the shelter’s stage, price, live collision, or production implementation.

- A new rear bearing tie is housed into the original uprights, below the gable. Both rear knee tips now enter this tie’s footprint and height, rather than ending on separate unreinforced plank faces. Front braces and the ring-door approach are not expanded into the entry.
- Six custom, rounded, UV-mapped bullnose shingles follow each eave’s inherited pitch. The thinner inner toes lap under the old course, nose and edge rounding replace the previous rectangular terminal blocks, and a long rounded timber fascia keeps the underside visually continuous.
- Basal stones are slightly taller at the upper lock and moved toward warm grey; lips overlap the adjacent old masonry to reduce the dark discontinuity. Earlier supported treads, blue shutters and bounded amber glass emissive are retained.

The exact exported GLB is 12,466,252 bytes, 124,440 triangles, 2 mesh nodes and 12 material primitives. SHA-256 3321c9829bd4b4acf1425b36abdc3415295136c6a497c3bcb0a4125ff44620d8. Its 16,452 added reinforcement triangles have zero conservative bound intersections with the defined above-tread door approach. This does not verify gameplay ingress or collision. Inherited material has normal and packed roughness/metallic textures; new materials have embedded basecolor and glTF roughness/metallic values, and the original body's UV-targeted glass has a separate embedded emissive map.

The four candidate views and two original matched comparison shots are separate clean Blender 4.3.2 imports of the exact actual exported/source GLBs. 158 px comparisons are readability stand-ins, not real gameplay or device results. See the exact per-image digest, textures and aperture test in [the candidate receipt](candidate-receipt.json).

## Independent verdict
The exact exported GLB re-import scored **9.5/10 for isolated art stills**. Earlier revisions scored 8.6 and 9.2. The reviewer rejected a face-applied eave, a floating-looking stoop, mismatched new stone and dark braces. The final re-review confirmed the rear braces visibly meet the bearing beam, rounded low shingles read as part of the roof, and the supported entry, warm glazing, shutters and masonry remain legible at 158 px. Minor finish differences between stone courses remain visible. [See matched angles](T11-reinforced-shelter-comparison.jpg).

This does not approve live placement, stairs/portal collision, navigation, mobile performance or purchase. The model is a review asset, not a shipping unlock. No Meshy credits spent.

## Reproduce
Run these with the immutable starter GLB from the parent design directory, Python 3 with NumPy and Pillow, and Blender 4.3.2. Run in a new writable staging directory.
1. Run `python painted_glow.py STARTER_DETAIL.glb glow.png`, putting glow.png beside generate.py.
2. Run `blender -b -t 1 --python-exit-code 1 --python generate.py -- STARTER_DETAIL.glb OUT 45,90,180,225`.
3. Run `python readback.py OUT`, `python doorway_clearance.py OUT/Havenline-T11-Reinforced-Shelter-Review.glb`, `python boards.py OUT`, and `python write_receipt.py OUT`.
