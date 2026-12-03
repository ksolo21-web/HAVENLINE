# Havenline 0.10.7 source handoff

This branch contains the editable source for every GDScript in the shipped 0.10.7 playground. All 140 scripts, including the map and roster action scripts, recompile byte for byte with Godot 4.7.2. The [script manifest](script-manifest.json) records the source SHA-256, shipped script SHA-256 and recovery method for every file. Recovered scripts retain the compiled behavior. Original comments and formatting may differ.

The signed APK supplies the exact shipped art, scenes, imported resources, project settings and Godot sparse index. Use it with this branch for the full playable 0.10.7 runtime. The GitHub editor asset tree has its own history and may differ from the APK.

## Run on Linux

1. Download [the signed 0.10.7 APK](https://havenline-t01-t10-download.ksolo21.chatgpt.site/Havenline-T10-0.10.7.apk) while signed in as the owner. Share the downloaded APK file with your team if it cannot access the link.
2. Use Godot **4.7.2-stable** and Python **3.11 or newer**. Run the following from this repository’s root. The script checks the APK digest and every sparse index entry before extraction. Allow space for the uncompressed game and temporary compiler output.

```bash
baseline=Playtests/T10-Feedback/Runtime-Source
qa=Playtests/T10-Feedback/Crude-Oil-and-Blades
python3 "$baseline/prepare_runtime.py" /path/to/Havenline-T10-0.10.7.apk "$PWD/.havenline-runtime"
for suite in test_oil.gd test_truck.gd; do
  profile=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
  printf '%s\n' 'HAVENLINE-ALFRED-V3-DISPOSABLE' > "$profile/L1-DISPOSABLE"
  XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache" \
    godot --headless --audio-driver Dummy --fixed-fps 60 \
      --main-pack "$PWD/.havenline-runtime/assets.sparsepck" -s "$PWD/$qa/$suite" \
      -- "--l1-disposable-profile=$profile" || exit 1
done
```

For Forge’s changes to an existing GDScript, edit it in `HavenlineLevel1/` and use a fresh runtime directory. The following command takes the current branch scripts, recompiles them, replaces the changed bytecode and rebuilds the sparse index. It leaves the APK and any previous output directory intact.

```bash
python3 Playtests/T10-Feedback/Runtime-Source/prepare_runtime.py \
  /path/to/Havenline-T10-0.10.7.apk "$PWD/.havenline-runtime-edited" \
  --source "$PWD/HavenlineLevel1"
```

Use `.havenline-runtime-edited/assets.sparsepck` when running Godot. An unchanged checkout produces zero script overrides. This script overlay handles the existing 140 GDScripts. Adding a new script, scene, or art asset requires adding its exported resources and remaps or using the regular project export workflow.

## Carry forward the two new regressions

- **Deposit stops when the stick moves.** Begin with `field_context.gd` and `field_depot.gd`. The context director is fed a movement request separately from player speed and actual proximity. Trace when a warehouse deposit is selected or cancelled, then compare moving inside the valid loading area with walking out of it.
- **Save work during transfers.** Begin with `field_carry.gd`, `field_opening.gd` and `field_save.gd`. Stock landings already coalesce signals within one tick. Individual non-stock landings can emit separately, and stock can land across many ticks. Measure commit counts by destination and during mixed loads. Preserve exactly-once material accounting and test close/reopen mid-transfer.

These issues are open on this baseline. The 84 earlier oil and truck checks cover their original scope.

[0.10.7 signed receipt](../Crude-Oil-and-Blades/Launch-Report/signed.json) · [Oil and truck checks](../Crude-Oil-and-Blades/gameplay-verification.json)
