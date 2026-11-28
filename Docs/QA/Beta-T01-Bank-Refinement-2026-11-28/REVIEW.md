# T01 bank mesh and performance comparison

This review branch retains the rejected `8e7200e` experiment. The refined meshes use the published Havenline bank pines as source. Each crown and underside changed from 9,360 to 2,880 triangles. Original trunk geometry and embedded material maps verified byte-for-byte. The founding and west routes retained the pad approach, ordinary movement, pinch zoom, orbit harvest and five-second tree return. [Mesh audit](Traces/bank-audit.json) · [West route](Traces/witness.json)

## Independent visual result

C1 failed at 9.2 for reference fidelity, 9.3 for visual language and 10 for cross-view consistency. At normal gameplay size and under real 2× pinch, the revised crowns look rounded and the dark flank reads as a wedge. The reference places its strongest shelf contrast beneath a broader light face. The result rejects using this asset variant for approval. [Original judgment](C1-independent-session.json) · [Validated record](C1-validation.json)

Two separate material controls retained the dark wedge with shadow reception disabled and with normal-map relief disabled. The shortened native 4K clip records an early video sample on this exact rejected candidate. Its 38 frames are insufficient for a complete fall or shipping review. The branch records no new C2 verdict. [Lighting control](Diagnostics/crown-contact.jpg) · [Partial native clip](Diagnostics/V5-rejected-preview.mp4)

## Performance on the exact candidate

The four workloads exercised the founding clearing, west grove, east crowd and south gate on the full 3840×2160 Ultra render setting. All quantitative fields apart from rendered CPU time passed. The peak measurements were 487 draw calls, 706,470 submitted primitives, 1,021.73 MiB texture memory and 2,533.82 MiB process high-water memory against a 2,560 MiB process budget. The actual private signed Android package measurement was 298.73 MB using the active delivery roster. Obsolete preview and authoring inputs are listed in the export receipt. [Quantitative C6 result](Performance/v5-quantitative-gate.json) · [Export receipt](Performance/v5-download.json)

Rendered CPU time peaked at 597.75 ms by worst-scene p95. Linux scheduler counters place 592.95 ms of that sample inside viewport submission on this CPU-only graphics backend. The main repo gate permits 10 ms. An alternate accelerated renderer was unavailable in this workspace. This replay measures the current host and leaves handheld frame timing and thermal behavior unverified. [Raw rendered workload](Performance/v5-lab.json)
