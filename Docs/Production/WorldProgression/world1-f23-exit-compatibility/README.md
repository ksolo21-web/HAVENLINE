# F23: the draft Level 1 exit needs both a live transition and a save change

This headless witness reads the first level from the [pinned L1–10 data](https://github.com/ksolo21-web/HAVENLINE/blob/7a0f652c0e97229f71c8395ed9a401d083df94d5/Data/levels/world1_l01_l10.json). It targets the exact PR #117 engine (head 2d0dc4932bfaf3694cb1fc43d467539c094297b3, tracked game tree 98452ed03810338e1c18132a50ea97e09cb99bc2), Godot 4.7.2 ed1daf0bf.

The fixture creates all nine draft build receipts, a paid survivor, a conserved worker wood receipt, one processed wood/plank and a native one-meal sale. This is balanced test setup, not observed user play. Native inventory restore accepts all of it at Level 1, but the game's current Continue predicate still rejects the camp without watchtower, quarry drill, processed stone and an owl hit. Changing just the level marker to 2 also fails native v17 restore atomically. A positive control with the additional legacy requirements can continue and restores correctly at Level 2.

This is an executable baseline of the expected F23/SAVE18 gap, not a new balance requirement. Fix both the fresh-exit path and the persisted proof for that path. Preserve earned old Level 2 saves without making them satisfy new rules retroactively, and never raise an incomplete old Level 1 save merely because the task data changed. Suggested acceptance includes the new exit without the optional owl; individual missing prerequisites; the exact v17 Level 2 legacy positive case; and restart/duplicate protection after the fresh transition. No game, prices, level data, or PRs changed.

## Reproduce

Extract Data/levels/world1_l01_l10.json at the pinned commit, and run against the imported game:

```sh
godot --headless --path /path/to/HavenlineLevel1 --script /absolute/path/to/probe.gd -- /absolute/path/to/world1_l01_l10.json
```

Pinned L1–10 input SHA-256: `8df0b46b405727eb11acbc7c2d6ab11275960c4ddd4f1a6cf2f3d9ce088e6e8d`.
