# T11 device verification: measure the frame the player sees

Status: **not run on target hardware**. The 339 ms → 0.75 ms median is a Godot headless
resource + scene mount benchmark, not a measurement of on-screen construction latency.
The Level 1 project uses the Compatibility renderer. [Godot's guidance](https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html)
specifically notes that this renderer can defer shader work until the materials are first drawn.

## One paired run for each target preset and display profile

1. Use a signed QA candidate and a disposable copy of a returning camp with normally placed
   traffic and machinery. Record source/tree, APK hash, exact final asset hash, render preset,
   actual viewport resolution and display refresh, Android version, GPU/driver, thermal state,
   and whether the app/driver caches already existed. Never clear the owner's play data.
2. Keep the authored masonry/timber stage visible while final load is pending. Record monotonic
   timestamps/frame IDs for selection, final resource ready, authoritative save acknowledgment,
   final mount, and the end of the first engine draw after the mounted model is in view.
   [Godot's render signal](https://docs.godotengine.org/en/stable/classes/class_renderingserver.html#class-renderingserver-signal-frame-post-draw)
   marks an engine draw boundary, not Android display presentation. Correlate rendering markers
   with a device frame timeline and confirm first visible final pixels in real recorded playback.
   Do not call screenshot readback each frame or use capture overhead to score performance.
3. Compare fresh first reveal with repeat reveal in the same preset and camera after returning
   to the same disposable starting state. Report ready-to-mount and mount-to-first-visible
   separately; also record worst frame and misses against the device's actual frame budget
   (16.67 ms at 60 Hz). Repeat the route at normal speed and keep the audio and visual track
   together for independent animation/readability review. If performance capture and review
   recording cannot coexist without inducing overhead, make matched separate runs on the same build.
4. Only if repeatable first-draw hitch remains when the asset was already ready, compare a build that
   actually draws the final material, shadow and effect variants in a controlled loading view.
   A hidden or culled mesh does not test that. Keep the change only if hardware shows the
   advantage without unacceptable startup or memory cost.
5. Preserve the cover/inner touch/hold/release/resume route, readable overlays, door and collision
   walk, and verified persistent single payment. This recording does not substitute for
   the whole game's final combined performance test after T20.
