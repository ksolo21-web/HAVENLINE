# Warehouse refinery fit: stocked crude bay, live drum landing and door sweep

Follow-up to 955d44130eea99650fa25a8386a1c6cd9be9ad1f. Tested on PR #117 head 2d0dc4932bfaf3694cb1fc43d467539c094297b3, tracked game tree 98452ed03810338e1c18132a50ea97e09cb99bc2, Godot 4.7.2 ed1daf0bf.

In a disposable paid tier-three warehouse, the harness followed one actual crude drum from the player pack through joystick-triggered storehouse deposit. It recorded 16 of the actual moving mesh poses, the visible stocked item, and the calculated shelf landing pose. We also sampled 41 native slide fractions for the regular, armored and cutaway door leaves (246 bounds). The existing seven warehouse belt legs were sampled with their actual cargo meshes. Crude stock and unrelated builds are supplied as fixture resources; this is not an extraction/playthrough test.

- At +0.60 m toward the warehouse front, the candidate refinery casing clears the moving belts and sliding leaves, but does not clear the stocked drum at a 2 cm margin. Four moving drum samples are also in conflict.
- +0.63 m, +0.66 m and +0.69 m clear the belts, both representations of the resting drum and the measured sliding leaves. Each still conflicts with four moving drum poses. **None of these moves is ready to adopt.** A future candidate should solve the drum's approach corridor and prove full cargo, doors, actor passage and stocked visuals together, rather than simply resizing a clearance margin.

The test compares conservative model bounds sampled at discrete positions, not an observed rendered clipping pass. It checks both leaf sets regardless of cutaway visibility, does not approve the static door piers, and does not move the actual production object, change game code, tune recipes, or change a PR. Give any future candidate a normal-camera recording when geometry clears.

Run `bash run.sh /path/to/HavenlineLevel1` after importing its assets. Test output is captured next to the script.
