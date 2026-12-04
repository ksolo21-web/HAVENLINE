# Camp Move: pause while save is in flight

Reuses the Godot 4.7.2 isolated overlay from OVERLAY.md (proposed merge 5b05f3c5 with three candidate gameplay blobs from cd112f33). After native purchase and a settled reveal, a normal touch queues the move. Wait until the save scheduler reports busy and the old building/input are still in view. Then deliver the game's application pause notification, which flushes saves, followed by resume, a stale pointer release and Enter.

55 assertions passed on two guarded profiles across four launches. With the fixture lock, no movement, route invalidation, extra charge or disk change occurred. Without the lock, the move and input took effect once, and routes invalidated once. Neither stale input added a move or preview; both cold opens recovered one original receipt and the expected location. The injection exercises Godot's pause/resume notifications on desktop, not Android OS delivery or a physical Fold7. The tested build does not add the separate Build-dock patch. Formal review and TalkBack are open.

Run as in OVERLAY.md using probe_pause.gd. No reviewed branches, game files or workflows changed.
