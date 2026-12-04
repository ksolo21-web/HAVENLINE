# Normal-frame Camp Move save retest

Same imported Godot 4.7.2 overlay as OVERLAY.md (merge 5b05f3c5 plus three matching blobs from cd112f33). Unlike the immediate forced-flush cases, the outcome in this witness comes from the game's ordinary save polling during physics frames after native touch release. The existing checkpoint flush happens before placing, and the control's extra flush happens after the result only to check exactly-once behavior.

53 assertions passed across four launches: the save worker ran in each writer and the building and socket stayed at their old positions until it finished. Refusal left the old spot, route revision and disk bytes unchanged; success moved the cooker and input once and updated routes once. Both reopened correctly with the original receipt. Observed 762 ms (locked) and 755 ms (unlocked), headless on this worker with artificial 6 ms test-loop sleeps; not a device latency estimate. The candidate HUD supplies a Saving placement label while pending (source only, not a TalkBack test).

Control correction: the first attempt sampled the input socket while the 0.32 s purchase reveal was still scaling the cooker model. The probe now lets that tween settle (42 physics frames at fixed 60) before establishing its socket baseline. That pre-existing animation is distinct from placement. No runtime logic or candidate branch changed.

Use the commands from OVERLAY.md with probe_poll.gd. Android app suspension, TalkBack and formal review remain open.
