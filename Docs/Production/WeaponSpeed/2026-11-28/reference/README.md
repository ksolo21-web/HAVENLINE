# Weapon orbit: original-recording evidence

**The first observed axe upgrade clearly changes the visible count from one to three. These recordings support further spin-speed calibration work, but do not establish exact native speed tiers.** This is a frame-by-frame and timestamp analysis of source images. It is not continuous playback or audio approval, a runtime test, or certification that the game matches the complete references 100%.

## Bounded findings

| Segment / method | Recording-time period | Evidence and qualification |
| --- | ---: | --- |
| Starter, B 5.399144–6.526856 | About 0.885 s/revolution | Eight accepted head centroids; constant-center projected-orbit fit. RMS image-space residual 10.3 pixels. A center-drift variant gives about 0.877 s. |
| First post-purchase, B 14.411867–15.311700 | About 0.850 s/revolution | Seven accepted points under a same-head continuity hypothesis. Allowing center drift changes this to about 0.829 s, demonstrating short-window model sensitivity. Identical heads cannot be individually identified through occlusion with certainty. |
| Longer first post-purchase, B 14.411867–16.816200 | About 0.86 s/revolution | 25 points spanning about 2.75 inferred revolutions. Three-fold pattern analysis gives 0.8585 s in the stated baseline; five stated center/ellipse variants give 0.8565–0.8613 s. This range is model sensitivity, **not** a statistical confidence interval. |
| Existing native source, commit `fad3af0a45e94262737077ae513827b5042adb41` | `PERIOD := .89` | Read-only source observation in `HavenlineLevel1/weapon_orbit.gd`, with its source B 5.40–6.50 measurement comment and `UPGRADED_RADIUS := 1.23`. No native execution was performed here. |

The baseline longer fit has an apparent recording-time angular rate about 3.1% greater than the starter fit. Do not convert that number into an approved upgrade percentage: changing projection, head-centroid shape, camera/player motion, occlusion, sampled video poses and source editing remain systematic uncertainties. The difference does not establish that the original game's upgrade intentionally changes angular speed. The existing historical sampled-sheet starter fit was approximately 0.8863 s/revolution, consistent with the fresh starter estimate at this precision.

Three identical evenly spaced heads repeat the visible pattern three times per individual orbit. Divide the pattern repetition frequency by three to obtain per-head revolution frequency. Multiply the pattern repetition period by three to obtain the full-revolution period. Otherwise, a count upgrade can be mistaken for roughly three times the rotation speed.

## Method and limits

Original decoded `best_effort_timestamp_time` values are the timing authority. Nominal FPS and the existing derived 10 Hz sampled clips are not used as continuous motion timing. `measurement-inputs.json` records exact source decode indices, PTS, crop hashes, pixel coordinates, manual ROIs, exclusions and corrected measurements.

Starter and short-window fits solve a projected sinusoidal orbit, with both constant-center and linear-center-drift variants. The longer estimate selects any one visible head in each approximately 0.1-second sample, normalizes its image-space coordinates with the stated projected ellipse, multiplies its angle by three, unwraps and fits phase against original PTS, then divides angular rate by three. It assumes three roughly equally spaced heads and the observed rotation direction. It does not assign proven physical identities to identical heads.

`post-upgrade-consecutive-cycle.jpg` contains 28 consecutive decoded original frames, B 14.411867–15.311700, with no skipped frames. It supports the three-head count and rotation direction across that first cycle. A separate center/ellipse stress case produces an unwrap alias; that case is retained in the results and excluded from the descriptive period range. It is not another speed tier. Later high-count upgrades are outside this bounded rate measurement and remain unresolved here.

The existing source ledger places the first axe-purchase strip around B 13.00–14.20. This analysis freshly verifies the earlier and later visible counts and rates; it does not freshly time the purchase trigger itself. Source A was inspected only at selected context probes and contributes no axe-period estimate.

The review corrected contaminated points rather than concealing them. Frame70's pad/handle-contaminated ROI was replaced by a clearly visible right-side head. Frame73's original ROI selected a ground pad; an intermediate correction selected a tree and was also rejected. Its final ROI selects the actual upper-left axe head. Original, intermediate and final coordinates and supporting crops are retained.

## Reproduce

Requires Python 3, NumPy and SciPy. Recompute all numerical fits from the published inputs:

```bash
python reproduce.py --output recomputed.json
```

With the original source B file, Pillow, `ffmpeg` and `ffprobe`, additionally verify the source SHA-256, every selected PTS and each ROI-derived centroid:

```bash
python reproduce.py \
  --video-b /path/to/Screen_Recording_20260817_124510_YouTube.mp4 \
  --frames-dir /temporary/havenline-verified-frames \
  --output verified-measurements.json
```

The script uses `ffprobe -show_frames -show_entries frame=best_effort_timestamp_time` and exact zero-based `ffmpeg select=eq(n,INDEX)` selection followed by the original `[170,920,740,760]` gameplay crop. Published evidence is further cropped to `[90,80,650,510]` within that image and resized for review. Annotation dots and ROI borders identify measurements; the underlying scene is unchanged. Raw videos, frame caches and phone/YouTube chrome are excluded from this publication package.

## Evidence inventory

- `measurements.json`: computed fit variants, assumptions, bounded conclusion and unresolved items.
- `measurement-inputs.json`: reproducible points, source frame identities, exclusions and revision history.
- `source-bindings.json`: original video identities and exact immutable Git blobs/SHA-256 values for native source and earlier reference records. Git bytes were locally verified; no fresh remote verification by this analyst is claimed.
- `one-versus-three-heads.jpg`: direct count comparison.
- `starter-measured-points.jpg` and `post-upgrade-measured-points.jpg`: accepted point evidence.
- `post-upgrade-consecutive-cycle.jpg`: consecutive original frame sequence.
- `point-revision-evidence.jpg`: rejected and replacement measurement selections.
- `evidence-crops.json`: image derivation and annotation descriptions.
- `reproduction-check.json`: observed checks run on this package.
- `manifest.json`: publication file identities.

**Planning consequence:** keep weapon count, radius and per-head angular speed as separate upgrade parameters. Add reference calibration and runtime acceptance checks before approving any native speed progression table. Preserve the current measured starter baseline until a separately validated change is justified. This package supplies evidence for that work; it does not close those implementation or fidelity gates.
