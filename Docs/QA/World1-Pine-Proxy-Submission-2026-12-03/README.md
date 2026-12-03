# Forest proxy submission witness

In [#147 at ff61be79](https://github.com/ksolo21-web/HAVENLINE/blob/ff61be79adac83aa9dad35c13a66f770f466763d/HavenlineLevel1/field_forest.gd#L47-L57), hiding a batched pine proxy scales it to 0.001 and lowers it 12 m without reducing the instance count. An isolated surfaceless OpenGL check models that submission pattern on Mesa llvmpipe (LLVM 19.1.7):

| Case | Primitives submitted | Samples passed |
|---|---:|---:|
| Two visible proxies | 2 | 90 |
| Second proxy shrunk and offset | 2 | 45 |
| Shrunk proxy plus standalone live mesh | 3 | 90 |
| Removed proxy plus standalone live mesh | 2 | 90 |

Run `python3 probe.py` on a Mesa EGL host. This is a component-level mechanism check using triangles, not a Godot frame trace. It does not allocate the 98,532 extra primitives in the [paired Level 1 Ultra inner run](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47210041791/job/144626488566).

To quantify in-game, log sightline-only live instances separately from harvest-driven promotions, and count inactive proxy parts still submitted. Compare the same worker/route with sightline promotion off for diagnosis only. Then try compacting active proxy slots (with reverse indices valid across releases and camp refresh), keep the cutaway, and replay the seven silhouette checks and before/after harvest contact prior to the full matrix. Do not raise budgets or remove visibility support to pass.