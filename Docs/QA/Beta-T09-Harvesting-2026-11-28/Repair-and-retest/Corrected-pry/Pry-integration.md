# Level 1 salvage pry and survivor harvesting tools

The corrected Meshy pry keeps the brass rivet and cyan paint on its front, an unmarked steel-blue back, the swept steel hook, the wrapped orange grip, and an open working fork. The final model uses 3,020 vertices and 4,279 triangles. The 1,325 grip-band vertices remain at their original positions. The bite point stayed within 8 nanometres of the runtime hook marker. The model carries a packed material texture for the steel, enamel and wrap. [Reference and native views under matched light](v2-reference-comparison.jpg) · [Fixed world lighting](v2-fixed-comparison.jpg) · [Geometry record](Refined-geometry-v2.json)

Meshy task `01a227a3-b170-7702-a103-823f7347f815` produced the source. The owner-selected shape comes from `a868ae89cdf2f120b478aa0a48fff35e09cc465c`, file `Docs/Design/RenderArchive/2026-11-23/selected/equipment/salvage_pry_tool.png`. The runtime mesh has SHA-256 `1da56cc25e36a6ffceb3c212aa657137b635a83ce0bda2fb620c54d816703f66`.

| Native check | Result |
|---|---|
| Four visibly different lead bodies, five approach bearings each | All 20 completed the donor cycle, landed one payout contact, interrupted before a second contact, and returned to orbit. |
| Solid pry against every skinned body triangle at 120 Hz | All 2,040 tool-visible poses held the textured wrap. Zero intersections with the remaining body surface. Neither the working hook nor the split tine tips entered the gripping glove. |
| Grasp and bite precision | Worst palm marker error was 0.000956 mm. Worst measured hook-to-surface distance during the contact window was 7.633 mm. |
| Default paid survivor using axe and pickaxe | Both gloved palms contacted each shaft on all 187 samples per swing. All 29,888 body triangles were included. No part of either head crossed a glove and no part of the remaining body crossed the tool. The native worker struck both the rooted tree and the mineral bank. |
| Ordinary gameplay camera | The two jobs and the equipment silhouettes read at 1× and 2×. In the rear-quarter view, the pick handle covers part of the far glove. Front, side and overhead views show the hold. The default survivor has two mitten meshes and an 18-bone rig. |

During development, changing the free wrist on the alternative lead bodies brought the prior wrap and fork into the right forearm as the stroke ended. The replacement uses a measured local guard grip for each coat and eases from the free hand on entry. The release evidence records the first approach and an interrupted subsequent stroke at 0°, ±24° and ±52°. It includes fresh physics states, collision counts, engine checks and all participating source hashes. [Source-bound lead sweep](Assembled-pry-120Hz.json) The optional attachment named `Pry-native-traces.zip` contains the raw native poses and replay program.

The survivor's standard field views use the gameplay camera. The inspection plates replay the same duty's captured skeleton and mounted tool under studio lighting. The largest difference between an independently reconstructed joint origin and its recorded native position across the six replayed poses was 7.874 μm before applying the recorded matrices. [Field views](Survivor/Forester-gameplay.jpg) · [Axe inspection](Survivor/chop-gameplay-pose.jpg) · [Pick inspection](Survivor/mine-gameplay-pose.jpg) · [Worker collision scan](Survivor/dense2/Full-mesh-contact.json) · [Worker route](Survivor/dense2/Native.json)

These are Linux Godot 4.7.2 measurements on isolated profiles. The existing field canister triggers a UID fallback warning and successfully loads its image by path. The scores and release decisions for other gameplay, Android hardware, audio and the complete project are recorded by their respective reviewers.
