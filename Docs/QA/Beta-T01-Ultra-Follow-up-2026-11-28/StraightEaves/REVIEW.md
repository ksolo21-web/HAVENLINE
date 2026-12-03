# T01 independent review for revised pine eaves

Frozen runtime `6782dc2226790687e28cef878b18e57c4271083b`. Builder /root. Independent reference reviewer /root/capture.

Havenline's bank-pine eaves end in longer straight spans at varied angles. The updated meshes preserve each bank variant's prior maximum radius and use the same trunk buffers, embedded maps, tip height, slate shoulder shading, and closed eave seams.

| Review | Result |
| --- | --- |
| C1 | Pass. reference fidelity 10/10, visual language 10/10, cross view consistency 10/10. |
| C2 | Pass. geometry contact 10/10, clipping seams 10/10, intentional gap integrity 10/10, cross view integrity 10/10. |
| Accessibility | 249/249 checks passed. |
| Gameplay | 3/3 seeded touch routes passed. The native west run verified the same bank pine after its five-second regrowth. |
| Broader regression | 11/12 suites passed. The baseline also fails the extreme warehouse stock display check. |
| C6 | Open. Worst scene p95 CPU was 819.20 ms on Mesa llvmpipe. The CPU limit is 10 ms. Process memory was 2,362.70 MiB and texture allocation was 829.73 MiB. |

C1 and C2 used 3840×2160 gameplay stills, including real 2× pinch. C2 also reviewed 180 consecutive 1280×720 frames of an actual bank tree's fall and three historical problem poses. Three more 4K diagnostic frames compare the same west pose with the bank materials' shadow receivers and then the sun's shadows disabled.

Performance captured four ordinary rendered frames in each of four play states at 3840×2160, internal scale 1, and 4× MSAA. The app-size witness is an isolated, signed and aligned arm64 package.

Package size 298.749186 MB. Peak draw calls 488. Peak submitted primitives 708,148. GPU frame timing and sustained mobile refresh remain unmeasured.

### C6 open findings

- cpu_frame_ms must be finite, nonnegative and <= 10.0

