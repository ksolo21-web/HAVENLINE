# Level 1 Android CI review build

The Level 1 CI workflow tests and packages the same checkout and boots the exported field for 300 fixed-step frames. Pull requests touching HavenlineLevel1, the Level 1 tools or the Level 1 workflows run both jobs. Docs-only pull requests skip these jobs.

For a local run on Linux, install Godot 4.7.2 on PATH, its matching Android debug/release export templates, Java 17, Android platform-tools and build-tools 35.0.1. Set JAVA_HOME and ANDROID_HOME to those installations. Run from the repository root:

```bash
export RUNNER_TEMP="$(mktemp -d)"
export GITHUB_RUN_NUMBER=1
python3 -m unittest discover -s tools/havenline/level1
bash tools/havenline/level1/android/build_debug_apk.sh
```

Read `$RUNNER_TEMP/level1-ci/reports/apk-report.json` for the checked-out commit, package identity, SDK levels, APK size/hash, elapsed export time and pack smoke result. The local APK lives beside the reports. Delete the private temporary directory when finished. The script refuses to overwrite an existing project preset. It hydrates and imports the source assets, signs with a fresh temporary public Android debug identity and removes the copied preset and signing material on exit.

The debug-signed review package uses the separate application ID com.havenline.levelone.ci. Play distribution requires the team's separate offline release signing process. CI has no release signing credentials. Pull requests publish only text reports and logs. Manual dispatch defaults to keeping the APK private to the runner. Selecting upload_apk explicitly exposes the binary as a publicly downloadable artifact for three days.

The size limit is 352 MiB. The first measured arm64 export was 297,092,182 bytes (283.3 MiB), leaving about 24% headroom. The review preset exports GDScript as source: Godot's tokenizer eagerly compiles inactive legacy previews that reference removed prototype scripts. The build extracts the checked-out commit with git archive and sets editor/export/convert_text_resources_to_binary=false only in that disposable staging copy. Godot otherwise also loads the inactive previews during scene conversion on a cold export. The QA filters stay identical, the verifier compares the exported main scene and both legacy preview scenes to their source bytes, and every engine diagnostic remains fatal.

The pack boots from an empty working directory with a test-only timer beside the PCK. The timer leaves the project's main scene setting intact. At frame 300 it prints its checkpoint and signals the window to close, exercising the field's existing save and audio shutdown handler. The timer and settings override are outside both the APK and the PCK. A premature exit, missing checkpoint, timeout or engine error fails the smoke.

## Private release AAB with Play Asset Delivery

Run `bash tools/havenline/level1/android/build_release_aab.sh` with Java 17, the Android SDK platform 36 and build tools 36.1.0, Godot 4.7.2 with its verified `android_source.zip` export template, and `BUNDLETOOL_JAR`. Use a private `RUNNER_TEMP`. Set `PAD_TEMPLATE_DIR` if the pinned template lives outside the usual Godot data directory.

The exporter stages the committed project, then splits its untouched imported assets between the base, `field_core`, `expanded_camp` and `snow_vehicles`. The signing identity, signed review bundle and generated APK set are temporary. Only JSON and Markdown receipts remain in `RUNNER_TEMP/havenline-pad/reports`. See [the World 1 packaging notes](../../../../Docs/Engineering/w1-asset-delivery-2026-12-03.md).
