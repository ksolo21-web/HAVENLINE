# Narrow counter: warehouse refill, two-meal order, and cold replay check

Desktop headless Godot 4.7.2, fixed 60 simulation ticks/s. Source 461084002b78869c1d655f056ad278adc9cdf652; HavenlineLevel1 tree 98452ed03810338e1c18132a50ea97e09cb99bc2 also matches PR #117 head 2d0dc4932bfaf3694cb1fc43d467539c094297b3. No changes to either PR or game runtime. Disposable profile cloned from the existing paid camp fixture (one earlier sale); subsequent wolf drops and conveyor arrivals use the native game. The probe invokes relocation directly rather than exercising the Camp Move UI. This test extends the receiver test by leaving the counter narrow instead of moving it back to the wide bay.

- Launch 1: eight staged meals and two warehouse meals saved.
- Launch 2: relocate to the two-place bay. Warehouse feed resumes as spaces open; nine new transactions include one two-meal order. Ten new meals sold and +10 cash, all balances conserved.
- Launch 3: narrow placement and aggregate sale/payout counts survive; no stock and no replay during 600 ticks. The assertion label mentioning receipts on this launch refers to persisted aggregate counts, not per-ID storage. The legacy `cold` flag describes the script's second mode only; the third mode is also a fresh process.
- 20/20 checks across the three launches. This proves the current one/two-meal behavior, not larger or mixed orders, visual review, mobile performance, or a complete T12 pass.

Run `bash run.sh /path/to/imported/HavenlineLevel1`.
