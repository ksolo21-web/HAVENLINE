# Camp Move: persistent error text under large UI and fold resizing

Evidence for the combined candidate `8a1553c4dcf40f04ce0e3689213807db20a4c1d2`, not an additional production patch. Use its baseline and consolidated patch to reconstruct an imported disposable Godot 4.7.2 game. Confirm the file hashes before running the probe.

Run `bash run.sh GAME --fault` and `bash run.sh GAME --fault --captions-on` in isolation. A controlled native journal lock rejects the cooker placement. Both cases enable the game's Large UI control (1.15 scale) and reduced motion, then exercise Cover → Inner → Cover using 360×840, 720×840 and 360×840 desktop window sizes after the error. Check the whole persistent error label and card against the game's logical safe area. The probe checks every wrapped line is visible in the Label, that its text and the polite accessibility metadata survive resize, and that a new process restores unchanged position, bytes and purchase. This is a layout/readability geometry check, not a visual score or a test of actual Android insets or spoken TalkBack output.

Initial suspicion that the candidate might need manual word wrap was not borne out: the exact existing candidate already wrapped the full line into two visible lines at both sizes. No additional game code was necessary.
