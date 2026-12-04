# Combined T11 Build touch ownership and Camp Move save checks

December 4, 2026 UTC. Evidence only; nothing applied to PR #117 or a playable release.

- PR #117 head: `2d0dc4932bfaf3694cb1fc43d467539c094297b3`.
- Exact proposed merge: `5b05f3c58eff08c098fa0849c4b7849f1d84fb24`.
- Starting overlay: the three placement files from `cd112f33c266206a6035a2177eb1d6cf18687bdf` described in [OVERLAY.md](OVERLAY.md); retain the proposed merge's save and map implementations.
- On that disposable overlay, apply the two-file [Build dock candidate patch](https://github.com/ksolo21-web/HAVENLINE/blob/ca39224655d7def416f0275076742c533f7a6d76/Docs/Production/QA/2026-12-01/t11-dock-contact-ownership/candidate.patch) with `git apply --check` followed by `git apply`, no conflict or fuzz reported.

| Runtime file | Combined Git blob |
|---|---|
| field_camp_dock.gd | b31e50a4b14c8bbce95d3eade15dae3acd35405e |
| field_camp_layout.gd | c9c4ca63980700c1aa2036088f9ef6949e005086 |
| field_layout_hud.gd | c8cec8522056b2a03a858141bcd8cb111e3a7404 |
| field_opening.gd | 3c3fd5a3b9f6db0995d52beb63a886953bc9eafa |
| field_save.gd | e7f4b832107dbab23f7b71cf478a859a2106d187 |
| field_world_map.gd | 2390646896ba198b0128c392f2dd45dffc3b26d3 |

Use Godot 4.7.2 headless, fixed 60 FPS, Dummy audio. Run the [dock evidence runner](https://github.com/ksolo21-web/HAVENLINE/blob/ca39224655d7def416f0275076742c533f7a6d76/Docs/Production/QA/2026-12-01/t11-dock-contact-ownership/run.sh) with the combined game and `--expect-fixed`, then run the [existing pause procedure](PAUSE.md) against the same tree, with separate disposable profiles and cold processes for the refusal and success paths. Assertions are counted per execution, not as unique checks.

## Result: 77/77 assertions over five launches

- Build dock: 22/22. On 360×840 cover and 720×840 inner emulated windows the second touch caused zero avatar travel, no camera ownership or zoom, and no inventory change. Resizing cleared both contacts and the finger ID could steer again.
- Placement worker refusal: 27/27 writer and 1/1 fresh process. Save error 44 retained the old site, socket, route revision and original paid receipt.
- Placement worker success: 26/26 writer and 1/1 fresh process. The new position and input socket published once, route revision increased exactly once, and cold restart retained the one original receipt. Resume input did not queue a second move.

[Machine-readable receipt](combined-dock-results.json). These are separate input scenarios on the same combined runtime, not a simultaneous dock/placement gesture, physical Fold7, TalkBack, performance certification or independent review.
