# T01 integrated canopy and Ultra review

Frozen runtime `25200e87d70ae27a6025453af5386f1168f4e0bb`. Builder /root. Independent reference reviewer /root/capture.

The bank variants use Havenline's native pine family. The wider middle and upper eaves overhang recessed shoulders beneath pale caps. The cutaway uses the same emission texture as the standing pine. The three variants preserve their source trunk buffers and embedded maps. The closed canopy faces use 3,240 triangles per tree, down from 9,360 in the source mesh.

| Check | Result |
| --- | --- |
| C1 | Reference fidelity 9.8, visual language 9.9, cross-view consistency 10. Open on the rounded terminal branch edges. The locked views show longer, straighter ends at uneven angles. |
| C2 | 10 in all four dimensions. The complete 180-frame fall passed, including the three previously problematic poses. The fall is 1280×720 at 60 simulation frames per second. The normal and 2× gameplay stills are native 4K. |
| Accessibility | 249/249 checks across native and headless layout fixtures. |
| Gameplay | The native west replay reached all waypoints, harvested and returned to the same pine after five seconds. The alternate south route passed. An initial east route stalled near its last point. Both the baseline and the integrated candidate passed all eight matched encounter seeds. The intermittent stall remains recorded. |
| Regression | 11/12 suites passed. The extreme warehouse stock display failure reproduces on the selected baseline. |
| C6 native 4K Ultra | 2,350.04 MiB peak process memory, 829.73 MiB renderer texture allocation, 487 draw calls, and a 298.75 MB signed arm64 package. The CPU gate remains open. Worst-scene main-thread p95 was 725.85 ms with llvmpipe against a 10 ms budget. |

Four ordinary rendered frames were measured in each of four gameplay states. GPU timing and sustained phone frame rate remain unmeasured. The Android package was exported for local size, signature and alignment verification. The stored report binds all 855 available playtest sources to their exact Git blobs.

The critics used the archived A 00:05 and B 00:02 canopy comparison, B 00:06 founding frame, B 5.4–6.6 second excerpt, and the selected owner forest and wood art.
