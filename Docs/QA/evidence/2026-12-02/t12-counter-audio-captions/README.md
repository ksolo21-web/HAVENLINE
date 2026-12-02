# Counter sale, cash pickup and warehouse deposit feedback

Godot 4.7.2 desktop headless (Dummy audio driver), fixed 60 simulation ticks/s. Source 461084002b78869c1d655f056ad278adc9cdf652, HavenlineLevel1 tree 98452ed03810338e1c18132a50ea97e09cb99bc2 also matches PR #117 at 2d0dc493. Each disposable profile stages paid prerequisites and one cooked meal at the counter. The native customer order, sale, player pickup, loading-area deposit and checkpoint run normally. Positions and time are driven by the probe.

- One customer buys the meal and leaves one coin. The player moves it from counter to pocket to warehouse; the fresh process retains exactly one earned and banked coin.
- Unmuted cue-start order: service_cash_paper, meal_handoff, service_cash_paper, deposit_wood. Muted: no cue starts. Cue routing is verified; this is not a listening review or a sound quality verdict.
- The control caption, Purchase complete, appears in both modes. With captions enabled, the three transaction events produce no event caption. The separate normal post-landing storage receipt still reads Stored · 1 cash. This is not a claim that the transaction lacks all visual feedback.
- 22/22 characterization assertions across four launches; no runtime source or PR edits.

Acceptance suggestion for the eventual feedback review: distinguish payment ready on counter, cash picked up and cash banked. Use available amount and actual handoff/arrival rather than announcing pending cash; do not announce durable success on a failed save; keep the separate storage receipt. Verify captions and listening on the real game build with music/effects mixed before acceptance.

Run with `bash run.sh /path/to/imported/HavenlineLevel1` and repeat with `--muted`.
