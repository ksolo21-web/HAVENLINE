# T11 counter placement: combined regression receipt

Exact PR #117 baseline: `2d0dc4932bfaf3694cb1fc43d467539c094297b3`. Its separate GitHub CI run 46539412971 succeeded. This receipt is for a **local two-file overlay**, not that CI run and not an approval or merge.

Godot 4.7.2 headless, fixed 60 simulation FPS, twelve game launches across six fresh disposable profiles. All six suites ran against the same final overlay, including separate-process reopen for each.

| Suite | Flags | Passed |
| --- | --- | --- |
| Existing counter restock | `--fixed` | 11/11 |
| Restock after ready preview | `--fixed --proactive` | 11/11 |
| Restock transitions into sale | `--sale-refresh` | 8/8 |
| Held confirmation, direct deposit fixture | `--disarm` | 9/9 |
| Held confirmation, paid belt's live delivery | `--disarm` | 10/10 |
| Focused original placement, including touch and keyboard | writer and cold reader | 29/29 |
| **Total** | | **78/78** |

Overlay SHA-256:
- `field_camp_layout.gd`: `09c975c6003e005dfe735ad994b8aecea725a31be8ac53b1624aebe1e120c646`
- `field_layout_hud.gd`: `b86a1abc30f7f6aef1764ceef373c728204187eec775f34d9183dbe93c0382dc`

The candidate disarms a held Place gesture during restock or sale and requires a fresh confirmation after the counter becomes available. The live-belt witness allows native physics to advance the stock and sale, then verifies a single sale and coin after cold reopen. Headless fixtures are not visual, device, independent-critic, or full T11 acceptance. The overlay was not applied to PR #117 or any shipping branch.
