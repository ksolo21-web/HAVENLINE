# T11 Reinforced shelter – isolated construction preview

This keeps the native camp, lateral doorway-safe fixed view, independently reviewed whole timber stage, and exact final reinforced shelter unchanged. It replaces discontinuous hand-picked diagnostic shots with one isolated Godot simulation sampled continuously at a fixed 15 frames per simulated second. Native UI is included in the 728×656 captures, with the 3D world rendered at half scale. Exact asset and synthetic fixture digests are enforced by the runner/runtime. No meshes are clipped.

| Time since accepted synthetic witness | Expected state |
| ---: | --- |
| −0.133 to <0 s | Awaiting confirmation, open build site |
| 0 to <0.55 s | Complete anchored masonry and tread, with readable state |
| 0.55 to <1.45 s | Whole braced timber skeleton on retained masonry |
| 1.45 s onward | Exact original final shelter, unchanged materials |

Collect with `bash run-playback.sh` (native X11 with bounded llvmpipe), then `bash encode.sh && python collect.py`. To rerun without replacing proof, set `T11_REVEAL_OUT_SUFFIX=-v2` before capture and pass the resulting directory to both postprocessors. Headless mode (`bash run-playback.sh headless`) checks the state and cadence without image readback. Frame logs are stamps of actual software readback, not device responsiveness claims; file duration derives from the fixed simulation interval. Transitions are whole-component stage changes; this is not physical placement animation or proof of aesthetically smooth build motions. Capture is deliberately silent; separate native mixer evidence is not used in this clip. No live payment/economy, user save changes, Android performance, or independent video release approval.

The first 728×656 native attempt stopped with exit 137 after one valid pending frame. That partial still is preserved in `x11/` and is not motion evidence. Lower-raster retry: `bash run-low.sh` uses 364×328 native output, 35% 3D raster, synchronizes the previous render and disables physical swap, while verifying caption and objective separation before each readback. Low-raster preflight kept the 694.7826×626.087 logical HUD and passed 27/27. Any low-raster movie is useful only as a stage/timing diagnostic; it cannot replace the high-quality independently reviewed keyframe. Pass `x11-low` directory explicitly to both encoder and collector. If this host cannot sustain repeated draws, preserve the completed still/keyframe and run the same QA capture on a machine with hardware-rendered Godot and enough memory rather than assembling a fake video.

The 364×328 attempt also stopped with exit 137. It produced four validated native JPEGs: pending at ticks −8 and −4 and masonry at ticks 0 and 4. Timber and finished states were not reached in that same process. No partial frames were encoded or joined with earlier stills/audio. `T11-native-playback-attempts.json` records the digests and outcome. This closes the software-renderer experiment, not the playback acceptance gate.
