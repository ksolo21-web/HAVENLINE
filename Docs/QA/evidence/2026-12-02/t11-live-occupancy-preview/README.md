# Camp Move: preview follows temporary occupancy

Source 461084002b78869c1d655f056ad278adc9cdf652, HavenlineLevel1 tree 98452ed03810338e1c18132a50ea97e09cb99bc2, plus existing combined overlays from placement evidence through 3bf69136. The incremental patch applies to the same combined overlay (layout SHA-256 737b50dc934e55006c375e683a7444a1954ba1685f403a7853e8c06cd17f9002; HUD SHA-256 6f89d48b1a8e17b1dac9fc0c4691aa8f8fe96e3cc3da990bcaaf9e8407186cbb). No direct changes to the production tree or PR #117.

The prior combined candidate prevents placement into an occupied destination but leaves the button disabled after the space clears, or silently refuses if a wolf arrives just before confirm. The incremental patch shows the admission reason immediately and refreshes an occupancy-only refusal at a bounded cadence when no gesture or save is active. It does not loosen any footprint, route, repair, payment or stock rule.

Desktop Godot 4.7.2, fixed 60 simulation ticks/s. Existing paid paths are staged, real wolf bodies are added/removed at the location, and the test advances the HUD sampling interval directly to make timing deterministic. The same held touch cannot arm itself after vacancy. Fresh confirmation persists the move once without a second payment. The prior sale regression still passes with save success and a real save-lock failure. 41/41 characterization and regression assertions across eight launches (11 prior, 11 candidate, 9 sale, 10 locked sale). Not independent visual QA or phone accessibility evidence.

Test the prior overlay with `bash run.sh /path/to/combined/HavenlineLevel1`; then apply `occupancy.patch` from the project parent and run `bash run.sh /path/to/combined/HavenlineLevel1 --fixed`. Prior sale test is recorded in 3bf69136.
