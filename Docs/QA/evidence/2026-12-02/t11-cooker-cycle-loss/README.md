# Destroyed cooker retains in-progress work on the legacy repair path

Desktop headless Godot 4.7.2 at 60 fixed simulation ticks/s. Source 461084002b78869c1d655f056ad278adc9cdf652, HavenlineLevel1 tree 98452ed03810338e1c18132a50ea97e09cb99bc2 (same game tree as PR #117 at 2d0dc493). Three native launches using a disposable save. Prerequisites, collected input and raid timing are staged; the native apron, raid damage, recovery, production and checkpoint paths are used.

- At destruction the native hopper contains one meat and 0.583 s of work. No cook completes during five simulated seconds broken. Both raw stock and partial work survive a cold boot.
- The legacy repair spends 12 wood, 8 stone and 5 metal and restores the original one-purchase cooker. It finishes the old batch in 65 ticks (~1.083 s) instead of the 1.65 s cycle for a new batch. Another cold boot retains one output, with no duplicate.
- The 11 true checks characterize existing behavior; this is not a policy pass or implementation of the approved purchase-at-Level-1 rule. Replacement should explicitly account for owned raw/finished materials, and should not silently inherit the destroyed machine's elapsed work. The disposition of retained raw material still needs a design decision; these measurements do not prescribe confiscation or a refund.

Run `bash run.sh /path/to/imported/HavenlineLevel1`. No production edits, price changes, or PR updates.
