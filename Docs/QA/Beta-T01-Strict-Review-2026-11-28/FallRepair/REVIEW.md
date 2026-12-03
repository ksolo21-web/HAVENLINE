# Falling crown follow-up

Candidate `c8fb8be` repairs the see-through foliage reported by the C2 review of `f74c96f`. Same-pose opaque controls reproduced the wedges. Rendering both surfaces of the original crowns and lips removed them. The gameplay repair selects this material as the tree begins falling and restores the standard material when the fall is over. Normal standing foliage and trunks use the usual face selection. [Earlier review](../REVIEW.md) · [Matched before and after](fall-comparison.jpg) · [Independent retest](independent-retest.md)

The native rerun matched actor position, active tree IDs and their fall phase at the three sampled ticks. The corrected runtime closed the exposed wedges in those views. Depletion, regrowth, perimeter safety, survivor harvest and touch/resume suites passed. This bounded retest records the corrected defect. Full current C1 and C2 approval requires a complete source-bound review, including the still-open forest art findings. [State trace](fall-state.json) · [Regression results](regressions.tsv)

## Targeted performance rerun

The renderer sampled the same live falls in the production presets at 3840×2160 output. The minimum two-sided surfaces column verifies that falling foliage was actually using the repair during the samples.

| Preset | Peak draws | Peak submitted primitives | Texture MiB | Minimum two-sided surfaces |
| --- | --- | --- | --- | --- |
| Ultra | 415 | 969,822 | 1,023.5 | 4 |
| High | 415 | 899,220 | 897.4 | 4 |
| Low | 412 | 778,521 | 806.5 | 4 |

The full four-scene run is retained on its original candidate. It includes the Ultra process-memory exceedance and the remaining C6 evidence gaps. [Targeted replay](performance-fall-replay.json) · [Full replay](../performance-replay.json)

The latest candidate passed 249/249 accessibility checks, including apparent target sizes, settings panel fit, muted damage caption and touch feedback across simulated and rendered layouts. [Accessibility replay](accessibility-replay.json) · [Safeguard](accessibility-gate.json)
