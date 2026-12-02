# World 1 Android physical-device profile addendum

Preparation only. Google Play remains on hold; this does not authorize Play Console actions, enrollment, uploads, a release, or changes to the 4K/60 target.

For the next authorized physical-device profile on the exact signed candidate, record commit, artifact SHA-256, package/version, OS, real RAM (record `adb shell cat /proc/meminfo` and retain its units), render size, refresh rate and preset. Use the Fold7 on the intended high preset and one supported 4 or 6 GB tier phone on its intended preset. Match Google's Total Memory ranges before assigning a tier; the marketed RAM may differ.

Repeat the existing frame-time route in a warm camp. Take memory snapshots at steady foreground load, just before and after cover/inner transitions, at fixed background intervals, after resume, and on the same repeated route; preserve raw snapshots with timestamps. `adb shell dumpsys meminfo <package>` and a Perfetto trace help diagnose allocations and spikes. Do not equate PSS, Private Dirty, or an individual bitmap snapshot with Google's field metric. Keep a separate field-evidence row for Android vitals once authorized real data exists.

[Google's February 2027 Play quality requirements](https://support.google.com/googleplay/android-developer/answer/17492799?hl=en-en) use a rolling 28-day P90 for anonymous RSS plus swap and for bitmap memory. For the game category, 4 GB tier limits are 2.25 GB foreground and 2.0 GB background; 6 GB tier is 2.75/2.5 GB; 12 GB is 4.0/3.2 GB; 16 GB is 5.0/3.5 GB. Track bitmap memory separately (Google lists 200 MB background and 400 MB cached). Record process states and visibly label engineering captures versus Play evidence.

For the signed-artifact receipt, check [target API 36 or higher](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-en) and inspect `android:appCategory=game` for the [Android 16 large-screen game exception](https://developer.android.com/about/versions/16/behavior-changes-16); neither replaces actual portrait/fold tests. Keep signing and [16 KB packaged and runtime checks](https://developer.android.com/guide/practices/page-sizes) on that same artifact.

| Device / mode | Package digest + preset | Scene / transition | Frame-time trace | Local memory snapshot/trace | Field evidence |
| --- | --- | --- | --- | --- | --- |
| Fold7, cover and inner | pending | warm camp, fold, background, resume | pending | pending | not collected |
| Supported lower-RAM phone | pending | same warm camp and background/resume | pending | pending | not collected |

## Keep the three display measurements separate

On the [current combined test build](https://github.com/ksolo21-web/HAVENLINE/blob/5b05f3c58eff08c098fa0849c4b7849f1d84fb24/HavenlineLevel1/orbit_visual_quality.gd#L113-L143), Ultra, High and Low all apply a 1.0× 3D scale. The logical UI canvas is not the rendered 3D target. The [World 1 release schedule](https://github.com/ksolo21-web/HAVENLINE/blob/172d3b56efe86f0c3c1436f2428781d43639f0da/Docs/Production/WORLD1_SCHEDULE_2026-11-30.md#L70-L78) separately calls for sustained 3840×2160 at 60 FPS under late-World-1 load.

For every cover/inner scene and preset, record separately:

1. **Measured internal 3D target:** width × height in pixels, renderer and scaling mode, scale at the start and end, and the evidence used to verify the dimensions. Do not use the UI canvas, a screenshot's size, or an assumed resolution.
2. **Android display output:** app drawable/surface size, physical panel size and active display mode/refresh. The [Fold7 cover and inner panels](https://news.samsung.com/global/samsung-galaxy-z-fold7-raising-the-bar-for-smartphones#Specifications) are below a literal two-edge 4K internal target; changing orientation does not change pixel count.
3. **Presented frame rate:** actual frames presented over the timed route and frame times, not the panel's selected refresh rate or a headless simulation tick. Attach the trace and note its duration.

Keep device-native input, Back, save and memory checks running on current presets. Label them device-native, not 4K certification. Before the full T68/T69 run, distinguish a device-native mode, a fixed 16:9 internal capture, and a full-panel-aspect [supersampled](https://docs.godotengine.org/en/stable/tutorials/3d/resolution_scaling.html) target. For sizing only, a full-panel-aspect target with both edges at least 3840 and 2160 is nominally about 5040×2160 on cover and 3840×3461 on inner (axes may swap; actual drawable aspect controls). These are not approved presets or measured performance. No render, art, or release requirements changed.
