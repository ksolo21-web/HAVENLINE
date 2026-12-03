# World 1 Play Asset Delivery

Integration base PR #142 at `bde462d7eda5cda3ec29ec8a0f40cd6fd2dfc927`.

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

Hosted run [47144091617](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47144091617) built and measured `0bbeea08077ca34fd3ea276f3b0074dd56fb4b46` with Google bundletool 1.18.3.
The device spec fixes ARM64, Android API 36, 420 dpi and English. The receipt update changes only documentation and evidence outside the measured Godot project tree.

| Module | AAB payload bytes | AAB compressed bytes | Bundletool maximum download bytes |
| --- | ---: | ---: | ---: |
| `base` | 182,468,415 | 119,252,784 | 119,336,479 |
| `field_core` | 148,532,923 | 144,589,418 | 144,618,888 |
| `expanded_camp` | 118,694 | 113,817 | 117,259 |
| `snow_vehicles` | 22,600,616 | 22,456,460 | 22,459,899 |

The combined install-time download estimate is 263,955,367 bytes. Base has 80,663,521 bytes of headroom.
The signed bundle passed the sparse manifest audit and both offline pack-boot checks. The archived full Level 1 offline playthrough remains recorded with its original source commit.

The Play delivery flow on a physical handset remains unverified. [JSON measurement and boot receipts](../../tools/havenline/level1/android/w1-asset-delivery-2026-12-03.json)

## Signed size repeatability

The original receipt reports 119,336,479 base download bytes. A fresh signed export at the final #141 head reported 119,336,503 bytes, a difference of 24. The two reports also show that the independent exports differed by 2 uncompressed base module bytes and 7 unpacked install-time resource bytes. Both accounted for 842 install-time resources. The same Godot source tree produced both builds with pinned tools and fresh signing keys. Those reports contain aggregate sizes, so the precise split between export differences and signing or compression differences is unknown. [Original receipt build](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47144091617) · [Final #141 build](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47145570726)

The validator now uses one validated, hashed AAB and produces two ARM64 APK sets with independent disposable keys. It records both download ranges, the AAB SHA-256 and the largest change between corresponding bounds. The same-input repeatability gate allows 1,024 bytes for compression differences in signed splits, keeping that allowance below 0.001% of the measured base. Both measurements must stay below the original 200,000,000-byte download cap. The original checked-in receipt retains its build provenance.
