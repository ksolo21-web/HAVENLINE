# Camp Move during cover-to-inner resize and back

Godot 4.7.2 ed1daf0bf, original PR #117 game tree 98452ed03810338e1c18132a50ea97e09cb99bc2 with the scoped async/cargo placement candidate from cd112f33c266206a6035a2177eb1d6cf18687bdf overlaid. The three candidate blob IDs: Camp Layout c9c4ca63980700c1aa2036088f9ef6949e005086, Field Opening 92f5c66cbbe251ae15bcd0813a6bc4fe806c1e1a, Layout HUD c8cec8522056b2a03a858141bcd8cb111e3a7404. The separate secondary-touch dock patch is not part of this test.

- On the 360×840 emulated cover, hold the actual Place here button for an owned cooker. Resize to 720×840 inner and send its old release. The unconfirmed move is canceled; no save request begins.
- Make a deliberate new confirmation on inner. Resize back to cover after the native worker starts, but before the game polls the result. The already-confirmed request survives; there is no pointer owner, second placement, or model/route change while waiting.
- In the successful profile, the cooker moves once to (4.75, 2.75), its working input follows and the route revision increments once. With a competing save lock, the same resize sequence leaves the cooker, input, routes, balance, and save bytes unchanged and reports the save error. Each result agrees with a fresh process, including the existing construction receipt and 4,000 staged stress receipts.

33/33 checks, across two independent disposable saves. This is real native desktop UI/input and disk behavior on resized viewports, not a physical Fold7, Android lifecycle, sustained FPS, or visual approval. Only QA evidence was added; no game or PR files changed.

```sh
bash run.sh /path/to/imported/candidate/HavenlineLevel1 --success
bash run.sh /path/to/imported/candidate/HavenlineLevel1 --fault
```
