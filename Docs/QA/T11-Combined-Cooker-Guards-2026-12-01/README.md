# T11: Cooker's two placement fixes on one game tree

This review attachment consolidates the [repair-boundary guard](https://github.com/ksolo21-web/HAVENLINE/commit/5276f42ec48d48865d69b4049e036a6acd416015) and [post-save cue synchronization](https://github.com/ksolo21-web/HAVENLINE/commit/eed048dfba761914e816e57e109ca8baf8cf4e2c) into a single patch against the documented [async Camp Move candidate](https://github.com/ksolo21-web/HAVENLINE/commit/8a1553c4dcf40f04ce0e3689213807db20a4c1d2). This is not a live branch integration or a new PR. No protected source changed.

Base `field_camp_layout.gd` SHA-256: `cec721bd81fd0739e3b97464fc5d4cd1239b62212a5afce41edf69dc8371d624`.
Patched SHA-256: `737b50dc934e55006c375e683a7444a1954ba1685f403a7853e8c06cd17f9002`.

Apply `combined-cooker.patch` to a disposable copy of that async tree and import with Godot 4.7.2. Run `bash run.sh /path/to/HavenlineLevel1` and `bash run.sh /path/to/HavenlineLevel1 --fault`. Each run stages a paid machine, damages it through native raid code, and uses the actual placement control. First a preview near the fence rejects the move with a specific reason without scheduling a save, altering the journal, or moving either cue. Then the same session tries a legal move: neither cue moves before durable acknowledgement; both follow a saved move, or both stay put under the native journal lock. A separate process checks the final cues, damage and receipt against disk in each case.

A previously saved edge position still has the separate legacy-load coverage linked above. This combined test does not include a worker repair, physical device, visual score or independent review.

29/29 scoped assertions across four launches, including two cold reopens.
