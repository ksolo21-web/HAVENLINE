# Campaign pad rollback repair probe

PR #137 exact source b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2; prior reproduction 75f2eafa2b11edc68affee43f333a26c5f8b19b8. Run `python3 verify.py` with Godot on PATH.

Godot 4.7.2 stable: 18/18. Restore original child visibility before refreshing price after rollback; detach only paid artwork, never the pad itself (the empty-kit completion uses it as a sentinel). Both paths restored the one-wood price and 74/75 fill in place, preserved hidden decoration, and kept the legitimately paid result in the success control.

Unreviewed component probe with stand-in ledger, layout, art and cost label and injected ERR_BUSY after paid presentation. No production edits. Before integration, clear cached child references when replacing a pad on layout rebuild. Test an earned Level 2 checkpoint using actual parcel and refused asynchronous save, retain a second paid pad as a control, and verify restart and absence of false paid cues.
