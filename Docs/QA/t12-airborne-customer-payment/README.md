# T12: collect landed customer cash while a second payment is still in flight

Native HavenlineLevel1 source 461084002b78869c1d655f056ad278adc9cdf652, game tree 98452ed03810338e1c18132a50ea97e09cb99bc2. Godot 4.7.2 headless with a disposable profile per scenario. Stage two meals and prerequisite ownership; let two real customer sales advance normally. Place the player at the real service point and use the production goods exchange.

During the second payment animation, the till has two committed units while one is in flight. Player pickup moves only the first; repeating pickup before landing pays nothing. Taking the second after landing collects the remaining one exactly once. In the separate restart scenario, quit with one coin collected and the second still in flight; on cold reload, the second is available once without replaying the sale. Sixteen assertions across four processes, all passed.

Run bash run.sh IMPORTED_HAVENLINELEVEL1 --normal and again with --midflight. Included logs are produced by the native probes. No game edits, device performance or presentation approval. This tests payment custody before bank deposit, not worker pickup or mixed-basket orders.
