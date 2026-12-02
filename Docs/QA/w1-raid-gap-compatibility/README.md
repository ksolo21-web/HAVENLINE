# Preserve older raid countdowns when shortening new waits

The authored 35–50 minute repeat quiet gap is already in Compass PR #119 and the copied data in PR #118. This investigation is not a rediscovery of the legacy 40–55 minute range. It considers save compatibility when integrating the planned range.

PR #117 runtime `2d0dc4932bfaf3694cb1fc43d467539c094297b3` applies one constant to both scheduling new repeats and validating a saved quiet countdown. With only the two scheduling constants changed, valid old snapshots with 3,175 or 3,300 seconds remaining fail to restore. A component-only fixture separates the legacy restore cap from fresh repeat scheduling, keeps 3,175 seconds exactly, counts down to the original deadline and starts one 300-second warning. It still rejects 3,301 seconds. Seven assertions passed using exact legacy director source and derived disposable fixtures.

Run `bash run.sh /path/to/imported/HavenlineLevel1`. No existing save file, engine source, PR, or pricing changed. This is not a whole-save migration test. The fixture leaves the existing failed-raid wait alone; its policy remains a separate integration decision. Forge should cold-open an actual supported pre-migration full save with a quiet countdown above 3,000 seconds and verify the exact remaining time survives another reopen.
