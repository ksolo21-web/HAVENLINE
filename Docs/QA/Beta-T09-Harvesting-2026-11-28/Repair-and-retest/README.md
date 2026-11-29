# T09 harvesting, combat and collection review

**Gameplay candidate** [b7d888cf](https://github.com/ksolo21-web/HAVENLINE/commit/b7d888cf57a8f2373373f2804e6f39513dfea950). This review applies to the field-opening scene on the T09 beta branch. [Source lineage for each recording](Source-lineage.md)

C2 geometry and C5 motion passed the current reference harness. All 4 C2 dimensions and all 8 C5 dimensions received 10/10. C3 and C4 specialist evaluations are in progress. [C2 approval record](Critic-review/C2-harness.json) · [C5 approval record](Critic-review/C5-harness.json)

| What to inspect | Evidence |
| --- | --- |
| A real wolf attacks while the lead mines at 2× zoom. The lead takes two bites, the quarry pays out and the defeated wolf drops meat. | [Portrait gameplay](Final-adaptive/Adaptive-portrait.mp4) · [Fold during the encounter](Final-adaptive/Adaptive-fold-return.mp4) · [All seven layouts and save checks](Final-adaptive/Gameplay-readback.md) |
| Characters 1–4 use orbiting tools for ordinary gathering and combat. The held Meshy salvage pry appears for the fuel action, makes contact and returns to orbit. | [Meshy tool and 2,040 visible grip samples](Corrected-pry/Pry-integration.md) · [Native Ultra fuel contact](Final-Ultra/Fuel-salvage-4K60.mp4) |
| All four leads run, stop, work, interrupt a second attempt and return to orbit. The six-angle review includes real-time and half-speed playback, soles, upper body and gear. | [Four-lead motion](Final-motion/Readback.md) · [Directly overhead views](Final-motion/Overhead/Readback.md) |
| A paid human companion chops and mines with the appropriate two-handed tool. Its boots settle through the stop-to-swing transition. | [Chopping](Paid-companion/chop.mp4) · [Mining](Paid-companion/mine.mp4) · [Before and after](Paid-companion/Readback.md) |
| Two couriers approach the same storehouse and transfer a mixed load. A cold restart also exercises a resource first delivered by a worker. | [Left approach](Final-warehouse/left-final.mp4) · [Right approach](Final-warehouse/right-final.mp4) · [Warehouse measurements](Final-warehouse/Warehouse-review.json) |
| The actual field and fuel mixes include music, ambience and synchronized effects. The focused clips retain the original level. | [Field audio](Shipping-audio/Field-gameplay.ogg) · [Fuel audio](Shipping-audio/Fuel-gameplay.ogg) · [Five short contacts](Shipping-audio/Event-listening/Listening/README.md) |

## Listening

The audio-capable reviewer heard both complete mixes. Another independent audio model correctly located the shelf sound in the full mix and three of five isolated sounds. It missed the isolated can landing. The five-cue results and identical-pair controls are preserved. Direct listening is complete. These listeners do not establish human recognition of every cue. [Blind listening](Shipping-audio/Listening.md) · [Event model and controls](Shipping-audio/Event-listening/Event-listening-index.json)

The GitHub reference lock and sampled sequences supplied the visual baseline. The authenticated repository LFS service returned an object-level 404 for the original Reference B hash. Exact soundtrack parity remains unverified. The combined T01–T10 app and physical performance checkpoint remains separate. The Ultra clip demonstrates native detail across 220 frames, recorded at a fixed 60 Hz simulation step. [Reference custody](References/GitHub-reference-custody.md) · [Native capture settings](Final-Ultra/Fuel-art-native-4K60.json)
