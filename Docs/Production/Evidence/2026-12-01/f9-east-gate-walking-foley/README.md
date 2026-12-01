# F9: camp-to-snow walking Foley and stale-input check

Native Level1 source tree `98452ed03810338e1c18132a50ea97e09cb99bc2` at `461084002b78869c1d655f056ad278adc9cdf652`. Run with Godot 4.7.2, using `bash run.sh PATH_TO_IMPORTED_HAVENLINE_LEVEL1` then `bash run.sh PATH_TO_IMPORTED_HAVENLINE_LEVEL1 --paced`. New disposable profile per run. Camp prerequisites and start point are staged; all movement in the measured route is through native input. The second run adds a 17 ms wall-clock wait per sampled physics tick to give the audio driver time to consume the voices.

- Same outward route in both runs: 8 camp and 4 snow foot contacts through the east gate. The contact coordinates agree with the camp boundary test for all 12 contacts on this route. This is not a general proof for every foot pose near every edge.
- In the paced desktop run, all 12 contacts started their matching sample. At settled idle, there were no additional contacts. The muted return recorded four contacts with zero step-sample starts. A finger held over simulated pause/resume could not steer or trigger further samples through a stale drag/release.
- An accelerated run can report valid contacts but no samples on the outbound leg; do not use that run alone as evidence that release audio is missing. This comparison does not isolate voice priority independently from elapsed mixer time.

15 behavioral checks passed across the two runs. Evidence is signal-level playback and role/position validation, not subjective listening, animation rating, or Android performance. No production source, workflow, review, or level rows changed.
