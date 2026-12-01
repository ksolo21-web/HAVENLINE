# Camp Move: failed save feedback with captions on or off

Baseline: disposable combined Camp Move/dock candidate from `e1d5c3b9796770a0f3a7b996b2a88f7182e709b2` plus the acknowledgement patch at `5a78a8dee28ea7524a327b4cc6f4b70a18adc6cc`. Headless Godot 4.7.2; no physical TalkBack test.

With captions off and a controlled save lock, the write left the cooker in its prior location and the existing camp card said “Field progress paused. Save error 44.” The named rollback was not visible and the camp card was not marked as a live region. This is not a claim about actual assistive-device speech.

The one-file candidate patch changes only Camp Move. If a submitted placement fails and pauses persistence, it makes the existing persistent error card a polite live region and adds “Move not saved. Building stayed in place.” It preserves the original diagnostics. It does not emit a second transient error caption or change the captions preference. A failure on an earlier unrelated save is not claimed as a failed placement write by this patch.

Run on the baseline with `bash run.sh IMPORTED_GAME --fault --baseline`. Apply `candidate.patch` with `patch -p0` in a disposable copy of that baseline. Run `bash run.sh IMPORTED_GAME --fault` with captions off, `bash run.sh IMPORTED_GAME --fault --captions-on` with captions on, and `bash run.sh IMPORTED_GAME` for the successful control. The runner uses temporary guarded profiles and an isolated settings directory. Logs include exit-time ObjectDB warnings on locked runs, including the baseline; assertions and a fresh-process reopen passed. Repeated process IDs in different test pairs are allowed; writer and reader in each pair are distinct.

Both rejected attempts kept the cooker and save bytes unchanged with one paid cooker. The successful control still displayed “Cooker moved” only after the save and cleared the text after selecting another item. Next physical check: at Cover and Inner sizes and with TalkBack turned on, verify the error is intelligible, unobscured, and announced once with captions on and off. No engine PR, protected file, or game data was changed.
