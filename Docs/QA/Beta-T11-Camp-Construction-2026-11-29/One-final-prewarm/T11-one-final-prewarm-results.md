# T11 exact reinforced shelter: one-final prewarm proof

Default native Godot 4.7.2 editor cooking produced a 4,931,334-byte PackedScene from pinned final GLB 3321c9829bd4b4acf1425b36abdc3415295136c6a497c3bcb0a4125ff44620d8. The unmodified default recipe retains Godot-generated LODs and shadow mesh. This is a disposable build/import artifact, not a new GLB, live gameplay code, or an independent visual pass for the cooked scene.

| Headless process probe | Samples | p50 | Worst observed |
|---|---:|---:|---:|
| Cold same cooked PackedScene foreground load + instantiate + mount | 7 | 338.602 ms | 550.545 ms |
| Ready prewarmed same PackedScene confirm + retrieve + instantiate + mount | 7 | 0.751 ms | 0.943 ms |
| Prewarm wait through commit, after request initiation | 7 | 362.198 ms | 389.887 ms |

Background decode is moved off the confirmation path, not eliminated. This compare holds the imported format constant. The earlier 248.4/456.2 ms runtime GLTFDocument number uses a different asset-loading path/process and is not the control for this comparison. Timing is first use per fresh headless process, with no reset of the operating-system file cache. Worst observed is not a deployment SLO. It is not Android, GPU frame, disk-cold or full-game performance.

The real request was IN_PROGRESS at acceptance in the pending test. The authored intermediate remained visible until the final was ready; 61 headless poll ticks had no empty sampled state. The pending path needed about 409.5 ms from acceptance to mount in that sample. Overlap of visibility inside a single no-yield event-loop turn is intentional to avoid an empty presentation. Exact final is instantiated off tree and only then mounted. Cancellation does not cancel Godot I/O; the single in-flight request is drained and discarded without attachment. A missing resource stayed on the intermediate and never installed a substitute. Duplicates failed; one mounted result per proof, no retained PackedScene wrapper or reused resource-cache entries after teardown. The temporary final memory budget is not certified by this async run.

## Asset parity

The initial exact storage digest gate failed for both recipes, as the raw and cooked vertex/UV/index storage differs; those originals remain in the smoke logs. The stronger geometry-aware witness compares each 124,440-triangle mesh across all 12 material surfaces bidirectionally, with cyclic rotations but no winding inversion. Default-cook max local position difference 0.00002867, max UV 0.00001526, max per-normal-component 0.007252. Node transforms, PBR tint/scalars and texture dimensions matched exactly. All 16 texture slots matched 225 distributed decoded probes each (3,600 RGBA samples; not complete images/render). A second fidelity-only recipe with generated LODs/shadows disabled was measured for equivalence only; the default recipe was selected for lifecycle and timings, so no shipping LOD tradeoff is implied. All mounted cooked surface hashes matched across 14 timing processes and the isolated committed logic cases.

## Reproduce

Run python run.py cook NEW-DIR, then python run.py parity NEW-DIR, then python check_geometry.py NEW-DIR. Run python run.py logic NEW-DIR and python run.py measure NEW-DIR. Each capture/log is exclusive. The fidelity recipe can be reproduced by prefixing PRESERVE_GEOMETRY=1 on cook for a different new directory. Not a final collision, renderer, engine-thread scheduling, or release verdict. No payment, price, actual user save, production runtime activation, or Meshy spend.

For replay from GitHub, stage the original exact final and phase GLBs at the paths specified by `run.py` relative to this proof folder, and copy this folder writable rather than modifying a team checkout. The pinned phase asset is in the T11 construction-phase evidence, and the final in the T11 CampShelter design folder.

If a production decoder fails after payment, keep the durable receipt authoritative and recover the same approved installed asset without a second charge. Retaining the interim is a QA visibility check, not a finished production error/retry or accessibility policy.
