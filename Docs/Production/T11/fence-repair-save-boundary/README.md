# T11 east fence repair: save before closing the gap

QA-only commit-boundary test, extending the earlier admission and detached projection checks. Engine tree 98452ed03810338e1c18132a50ea97e09cb99bc2 plus the existing candidate admission and repair helpers at c827de3243d0ab0e4a155bcc43ac850f6c581917. Godot 4.7.2 ed1daf0bf.

The native raid damage path leaves an east fence panel at zero HP with its collision layer disabled. A wolf entering the gap invalidates the original confirmation without changing the wall, stock, or journal. After the wolf leaves, a competing save lock fails the same valid repair without spending or restoring collision. The next retry updates the real native journal, spends exactly 8 wood and 3 stone, and only then restores collision in the same scene. Replaying confirmation does not charge again. A separate process loads the same journal and restores both the physical barrier's collision layer and the single charge.

The harness runs a synchronous test seam with host and carry ticks held, not an in-game repair button or an asynchronous shipping integration. No protected file, balance, schema, workflow, or PR changes. It does not establish user-input behavior, actor physics during an asynchronous wait, visual quality, or frame cost. A production integration still needs a bounded input/simulation hold or equivalent exclusion and exact journal acknowledgment. Do not use this harness on real saves.

After importing the candidate's game assets, run `bash run.sh /path/to/staged/HavenlineLevel1`. The script uses a disposable guarded profile and a fresh Godot process for each phase.
