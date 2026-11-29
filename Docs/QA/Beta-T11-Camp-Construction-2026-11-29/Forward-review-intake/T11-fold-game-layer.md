# T11 Fold trace smoke test: prove scope before the full route

No Fold capture is available yet. Do this on the same signed QA candidate and disposable
camp intended for the [full reveal protocol](../Combined-native-flow/T11-device-first-visible-frame.md).
No installation over the owner's production app, clearing app data, or renderer changes are needed
to prepare this test.

1. On each Fold display, identify the **rendering surface of the actual Havenline package**, not a
   window caption, proxy surface, keyboard, status bar, or full-display compositor record. Save the
   actual layer name and package/activity, and confirm that it follows gameplay across a short
   idle/motion sample. Re-identify the layer for Cover, Inner and after a fold/recreation. If more
   than one layer matches, stop and resolve it; do not aggregate them.
2. On the dedicated test device only, collect a bounded [Android per-layer SurfaceFlinger
   timestats](https://developer.android.com/games/optimize/framerate#measurement) capture and retain the
   unedited restricted dump for review. Select exactly the proven game layer and record its
   frame count and present-to-present histogram. Verify the sample interval against the timed route.
   Use a separate warmup or disable measurement when finished. Resetting timestats clears global
   profiler counters, not game state; do not reset shared profiling without its operator's agreement.
3. Read the [Perfetto FrameTimeline documentation](https://perfetto.dev/docs/data-sources/frametimeline)
   and verify coverage on the actual device. Do not assume its whole-display counters represent
   the game's buffers. Keep a trace without the game layer only as display-cadence evidence.
4. Use matched, uncut video to identify the first frame visibly containing the installed shelter;
   a histogram cannot identify that frame. Pair it with same-run engine markers for ready, save
   acknowledgment, mesh mount, and post-draw. Report an exact first-present timestamp only when
   a device presentation record can be attributed to the same game frame. Otherwise report the
   observed video frame interval and the separately measured engine time; no inferred millisecond
   precision. Use an external high-speed capture when measurement instrumentation distorts timing.

**Smoke gate**: known candidate; two validated game surfaces; plausible counts/intervals; visible
clip matched to the route; any uncorrelated quantities clearly labeled. None are passed by this
written protocol, and no first-draw hitch is assumed to exist.
