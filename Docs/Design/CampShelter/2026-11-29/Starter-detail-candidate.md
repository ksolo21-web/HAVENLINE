# T11 starter shelter: refined high-detail candidate

[Refined GLB](Havenline-T11-Starter-Shelter-Detail.glb) · [Matched visual comparison](Havenline-T11-Shelter-Roof-Comparison.jpg) · [Verification receipt](Roof-receipt.json)

Use this candidate in place of the earlier 108k collapse candidate in future test scenes. The Meshy master remains unchanged. The refined mesh is **107,996 triangles, 11,640,796 bytes**, approximately 90.5% fewer triangles and 73.3% fewer bytes than the master. The three original 2K texture payloads and material metadata are identical. It passed isolated Godot 4.7.2 import and instantiation (one surface; expected base, roughness and normal textures). No additional Meshy credits spent.

The method leaves the position, UV and normal values of retained source vertices untouched, selecting a simpler triangle index buffer using the attribute-aware routine in [meshoptimizer, pinned source](https://github.com/zeux/meshoptimizer/tree/2111560a8f647c51d0707b5e677019753e6ea080), then compacting vertex buffers. The Blender collapse and both normal reprojection experiments were less faithful; a 35,982-triangle experiment using the new method still showed dark streaks and small off-color patches at max zoom. It is not the recommended high-detail asset.

Independent review of the matched normal camera and four max-zoom sides found the earlier roof ripples largely resolved, with minor rear shingle contrast differences. The authoring previews use fixed camera offsets and spans (13 m and 6.5 m) from the current Level 1 project and a provisional 2.8 m model height. This is not an installed asset, live performance or a 9.5/10 approval. Placement, buy and upgrade binding, gameplay audio/collision, exact-build full visual approval and physical mobile validation remain open. Do not merge merely on this asset-stage result.

Reproduction: build the pinned third-party source as a shared library per its MIT license, then run `python build_starter_detail_candidate.py MASTER.glb OUT.glb LIBMESHOPT.so 108000` using NumPy. The independent comparison was built from actual renders of the output GLB.
