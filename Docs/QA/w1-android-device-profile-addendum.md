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
