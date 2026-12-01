# Camp Move: feedback tied to durable result

QA-only two-file patch to the combined asynchronous Camp Move and dock input candidate documented at `e1d5c3b9796770a0f3a7b996b2a88f7182e709b2`. It carries forward the polite status metadata measured in `0cd430f17fd5e910da0000b68f554ed0a6bf6c31`. Apply `candidate.patch` with `patch -p0` only in an imported disposable copy of that combined candidate, then run `bash run.sh IMPORTED_GAME` and separately `bash run.sh IMPORTED_GAME --fault`. Godot 4.7.2; separate guarded profile per case and fresh process for each reopen.

- With exact paid cooker ownership and captions on, the native input first shows “Saving placement…” while the cooker and saved bytes stay where they were. After an acknowledged successful write, the named “Cooker moved” status becomes visible and selecting another building clears it.
- With a competing journal lock, the cooker and disk stay unchanged. The overlay still closes on the save error, but a separate visible polite gameplay caption says “Move not saved. Building stayed in place.” Without captions the existing persistent save-error hint remains the standard feedback path; that preference branch was not exercised here.
- 14/14 native checks passed, including two cold reopens of the state described by the status, and one construction receipt in each case. This does not verify TalkBack speech/delivery, general scheduler ordering, Android frame times, or the unrelated gate/truck write boundaries.

The patch only touches Camp Move's own controller and HUD. No protected save/raid/vehicle file, production game or PR was updated. Physical screen-reader check remains required.
