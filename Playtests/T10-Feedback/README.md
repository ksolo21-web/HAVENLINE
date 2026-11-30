# T10 Android playground 0.10.2 (withdrawn)

The download page now serves the original 0.10.1. The separate 0.10.2 beta was withdrawn after an Android launch failure. [Original-signer update candidate](Checkpoint-Update/README.md)

This patch targets the owner-only T01–T10 playground distributed as `com.kaleb.havenline.checkpoint10`, version 0.10.1-checkpoint (11), SHA-256 `7782300ef477c364b4a67a1f5f170f97620ceea166bd7a6b9d29d4de2b61193b`. Its compiled runtime differs from the earlier T09 GitHub project. The branch preserves the existing project and adds this self-contained patch for the actual playground. Main task-plan baseline is `a4e643aeb563b6f9cfda8b840c0651d13326eec8`.

[Private Android playground download](https://havenline-t01-t10-download.ksolo21.chatgpt.site)

## Playtest

Install **Havenline T10 Beta** (0.10.2-playground, code 12). It uses a separate package and the review signing identity, so it can coexist with the original and starts with its own save. Try these in any order the unlocked purchases allow.

- Buy one axe upgrade and stay on the pad. Confirm one payment funds one upgrade. Repeated purchases take the starting axe to 3, 5, 7, 9 and finally 10. Reload between upgrades.
- Approach a plot from an edge or corner and finish its payment. Approach the truck purchase with the garage already built. Buy a survivor from the outside edge and stay put through the first assignment.
- Break a quarry from the outer edge of the orbit. Stand still for the pickups. Try the same bank after its five-second regrowth.
- Drive through either side of the gate approach, turn back, and dock from an offset. The rear stop must contain the truck. Check one-contact tree/rock clearing, cargo delivery and reload.
- Cross the narrow aisle beside the conveyor at an angle. Fund machines and a meal line while other work is in progress. Transfer a large mixed load and check final quantities.

## Packaging and verification

`Source/` contains editable versions of the changed runtime scripts. `patched-overrides.zip` contains the corresponding Godot 4.7.2 compiled scripts and four derived conveyor meshes used by the Android package. The packed meshes preserve each original surface, UV set, shader and texture binding. The build script rejects other base APKs. From this directory run:

```sh
python3 build_android.py original.apk patched-overrides.zip unsigned.apk
zipalign -f -P 16 4 unsigned.apk aligned.apk
apksigner sign --ks /path/to/authorized-review-keystore --v4-signing-enabled false --out playground.apk aligned.apk
apksigner verify --verbose playground.apk
zipalign -c -P 16 4 playground.apk
```

The signing key stays with the builder. Another key produces a different signed file and cannot update an installation signed with the review key. Verification includes the distributed file digest, byte-level comparison with the original package, and focused Godot scenario results. Timings are desktop runtime samples. The physical Fold 7 and its GPU frame times remain unmeasured.
