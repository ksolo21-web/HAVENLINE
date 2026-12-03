# World 1 Play Asset Delivery

Integration base `codex/w1-merge-readiness-2026-12-03` at `b99fbee57ce9d71794778f9b0d1a9c1a696b52ce`.

| Module | Shipping contents | Delivery | Prior debug APK proxy |
| --- | --- | --- | ---: |
| `base` | Engine, boot index, scripts, manifests, save code, shared field resources, UI and audio | Base | 111,656,935 bytes |
| `field_core` | Characters, studio, authored tools, the field hearth and forest assets | Install-time | 133,849,583 bytes |
| `expanded_camp` | The Level 10 fuel-canister works scene and its imported model | Fast-follow | 28,175,167 bytes |
| `snow_vehicles` | Garage and truck models and their imported textures | On-demand | 22,598,198 bytes |

The Gradle template treats the install-time pack as part of the app's Android asset namespace before the Godot main scene opens. The `field_opening.tscn` dependency audit walks the recursive static resource graph and emits UID mappings and literal loading candidates. Review also covered `field_art.gd`'s boot warmup, the conveyor module preload, the inlet fixtures in `field_station_kit.gd`, and the station catalog's dynamic works references. The old estimate placed a wider set of models into fast-follow. The cooker, counter, inlet, and conveyor remain offline because they are used during boot, Level 1 play, or legacy owned-state restore. The small Level 10 canister is independent at boot. Shared textures stay in install-time storage when a split model can mount against their existing path.

The PAD controller mounts the existing PCK resource paths when Play reports them ready. It preserves completed-works receipts with the existing offer marker while the optional finished art is missing. Level 1 can start with both optional packs absent. Snow art is requested for an already-owned garage or truck, or one level before the authored vehicle unlock. Download availability affects vehicle interaction and visual installation. It leaves the stored ownership and state intact. The headless pack test is built from the actual offline staged resource set. A handset Play delivery test is separate.

## Lossless aliases

The export reuses canonical imported payloads while retaining each original resource path and UID. All four groups are verified byte for byte before duplicate payloads are removed. The source models and textures retain their original bytes. A changed digest or a direct reference to a removed payload stops the build.

| Canonical filename | Aliases | Imported SHA-256 |
| --- | --- | --- |
| `straight_Meshy_straight.jpg` | `corner_Meshy_straight.jpg` | `5f2e6494f4296250e2117d196130d2916f64a06fd0ceeff086a3f8a62129f758` |
| `canonical_counter_CanonicalCounterPaint.jpg` | `self_service_counter_CanonicalCounterPaint.jpg` | `55e3a2ba9fc8b9f8191226006f5d2b993ff42e94c608aa863f25e850d688444b` |
| `dressed_block_0.jpg` | `finished_planks_0.jpg`, `quarry_spindle_0.jpg`, `shore_quarry_drill_0.jpg`, `shore_saw_bench_0.jpg` | `8fcc714ef75065a230aa3b434ec9833acc952f15781c7bd30a5249ce002ade4c` |
| `eastern_watchtower_0.jpg` | `tower_bolt_0.jpg`, `tower_launcher_0.jpg` | `ceea34cadf38e6038c0fc5d07850d8c24466de4cc56171771df671575717ca5d` |

Run `tools/havenline/level1/android/build_release_aab.sh` with Java 17, Android SDK platform 36/build tools 36.1.0, the verified Godot 4.7.2 templates, `BUNDLETOOL_JAR`, and a private `RUNNER_TEMP`. It generates an unsigned release-configured AAB, signs it only in the temporary workspace, verifies the bundle, and produces text download-size and pack-boot receipts. The bundle, APK set and signing files are deleted at exit. The final size gate is based on the ARM64/API 36 bundletool measurement.

## Measured release

The private release export and Google bundletool 1.18.3 validated packaging commit `4dc354375e2d4be43dabb976a58c209e240ca08b`. The device spec fixes ARM64, Android API 36, 420 dpi and English. AAB payload bytes are the unpacked module entries. The Play download estimates are the upper bounds for this device spec, expressed in bytes.

| Module | AAB payload bytes | AAB compressed bytes | Bundletool download bytes | #133 proxy bytes | Difference from proxy |
| --- | ---: | ---: | ---: | ---: | ---: |
| `base` | 182,467,007 | 119,252,427 | 119,335,883 | 111,656,935 | +7,678,948 |
| `field_core` | 148,532,946 | 144,589,459 | 144,618,917 | 133,849,583 | +10,769,334 |
| `expanded_camp` | 118,694 | 113,815 | 117,257 | 28,175,167 | -28,057,910 |
| `snow_vehicles` | 22,600,616 | 22,456,465 | 22,459,918 | 22,598,198 | -138,280 |

Bundletool put the combined install-time download at 263,954,800 bytes. The equivalent #133 proxy was 245,506,518 bytes. Base has 80,664,117 bytes of headroom beneath the 200,000,000-byte base cap. Each pack estimate is the difference between selecting `base` and selecting `base` plus that pack.

The signed AAB ZIP had one available install-time location for every one of the 842 files in the Godot boot manifest. The archived resources matched the sparse manifest’s hashes and totalled 251,166,182 bytes. The two offline pack boots passed. The owned v18 profile retained its truck and requested `snow_vehicles`. The packaged Level 1 playthrough paid all nine offers, used Continue, and reopened at Level 2 with both optional packs absent. The three phases passed with zero engine diagnostics and spent 106 wood, 42 stone and 9 meat in 377.14 simulated seconds. Android Play delivery on a physical handset remains unverified. [JSON measurement and boot receipts](../../tools/havenline/level1/android/w1-asset-delivery-2026-12-03.json)
