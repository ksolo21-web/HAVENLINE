# T85 offline production after equipment destruction

Source: T85 rev6 `dab2daa4f01222995bf5d2537ef71c0f877588e3`, `sim/economy_sim.py` and `sim/economy_w1.json`. Data PR #118 `c6a9762c5a7735ae288234db6f108249043e7017` references this model. The test creates two deterministic L11 model states, both with the cooker as the only owned equipment. The forced-damage case produces an actual 12 wood/8 stone rebuy obligation. No repair or rebuy is paid before either state goes away.

Both states receive 79.2 raw meat bundles over the eight-hour generation cap, attributed by the config to the camp cooker. The destroyed model's cached rates still grant the same result after refresh. This is a simulator eligibility finding, separate from the previously recorded oil-extractor ownership question. It is not an in-game stock duplication or a new pacing result.

Reproduce using `python3 probe.py /directory/containing/exact/sim/files`. For integration, separate receipts from operational availability: test no production from the destroyed cooker, then a Level 1 rebuy and resumed production in a new eligible period without retroactive grants. If intended design delivers raw meat through a different source, bind the rate to that source explicitly and retest. No economy files, gameplay, or PRs changed.
