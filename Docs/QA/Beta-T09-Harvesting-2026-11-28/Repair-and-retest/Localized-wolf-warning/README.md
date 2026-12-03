# Reading a wolf before it bites

A wolf actively pursuing the lead shows a hollow diamond beside its health bar. When it braces for a bite, a dark-rimmed triangle with an exclamation mark replaces the diamond. The imminent warning ends at jaw contact or cancellation. When the wolf switches targets, gives up or falls, the local warning clears. Regular wolves keep their green health fill and alphas keep their amber fill. [Source and original reference](Reference.md)

The field encounter pictured here is a real attacking alpha on a disposable copy of an earned paid-camp save. It injures the lead once, taking health from 30 to 26. The first brace frame precedes that injury. This field take includes more than one bite attempt, so its pursuit and first brace pictures are separately timed observations. The confirmed bite and defeat are independently bound to the same wolf in the included native trace.

| Gameplay view | Pursuit | Pre-bite warning | Actual damage | Defeat |
|---|---|---|---|---|
| 1280×720, normal zoom | [Pursuit](landscape/00a-Pursuing.png) | [First brace](landscape/01b-Active-attack.png) | [Impact](landscape/01d-Impact.png) | [Retired strip](landscape/02c-Defeated.png) |
| 1968×2184 Fold layout, 2× zoom, enlarged text, right-handed stick and reduced motion | [Pursuit](fold-reduced/00a-Pursuing.png) | [First brace](fold-reduced/01b-Active-attack.png) | [Impact](fold-reduced/01d-Impact.png) | [Retired strip](fold-reduced/02c-Defeated.png) |

Measured on the actual rendered glyph, the outline and light interior had 15.45:1 median luminance contrast on the first brace in both views. The original full-screen red damage flash lowered contrast to 7.60:1 on the normal impact frame. Reduced Motion kept full-screen flash opacity at zero, and the local contrast stayed at 15.45:1. The local warning is static and uses shape as well as contrast. The percentages and luminance samples come from eroded projected shape masks within the original lossless PNGs. Separate statistics in the ledgers also characterize the whole screen-space area, which includes nearby snow. [Normal measurements](landscape/Local-warning-readback.json) · [Fold measurements](fold-reduced/Local-warning-readback.json)

The 76 automated checks exercise regular and alpha wolves at 20 and 60 updates per second. They cover readable pre-hit lead time, exactly one closed-jaw damage receipt, dodging, sanctuary entry, retargeting, defeat and reset. The two played routes also passed their 48 gathering/return assertions each. These are software-rendered Godot viewports. Physical hardware frame rates were not measured. [Native component checks](Wolf-physics.json) · [Exact 979-file source binding](Source-after.json)
