# Lane D: counter meal-feed acceptance

Status: isolated witness only. No production scripts, scenes, schemas, save
rules, tender, prices, registration or gameplay were changed.

## Scope and evidence

- [Exact A1 feed](https://github.com/ksolo21-web/HAVENLINE/blob/1cece5633361f07cb56c49dd18ed76d9f2685631/HavenlineLevel1/field_counter_feed.gd#L76-L103), SHA-256 `fa3c0fadf10ef8ed94f0536ab101f299a87e2c3ee8fef9f8a4541a586b5aa3a6`.
  A standalone Godot 4.7.2 fixture calls its exact `step` and `ready` methods
  with synthetic source nodes, receiver and tracks. With eight supplied pieces,
  narrow stages two and passes readiness for two but not three; wide stages
  four and passes four but not five or six. A zero-meal request needs no run.
  No request stages nothing. Independently rerun: 11/11 assertions.
- [Exact counter](https://github.com/ksolo21-web/HAVENLINE/blob/1cece5633361f07cb56c49dd18ed76d9f2685631/HavenlineLevel1/field_counter.gd#L469-L494)
  also requires a front customer and all goods on the board, excluding inbound
  landings. When a serving feed is installed it additionally asks the feed to
  be ready for the meal **part**, not the total size of a mixed basket.
- The current [Market](https://github.com/ksolo21-web/HAVENLINE/blob/1cece5633361f07cb56c49dd18ed76d9f2685631/HavenlineLevel1/field_market.gd#L64-L84)
  rejects larger meal baskets before this feed gate. The fixture does not
  spawn real late orders, install the production geometry, sell, or test saves.

To reproduce, use an isolated minimal Godot project containing the pinned
`field_counter_feed.gd` at its root and this branch's
`HavenlineLevel1/tests/w1/d/meal_feed_boundary_probe.gd` as its standalone
SceneTree script. The test is deliberately absent from default suite discovery.

## Integrated acceptance after the order contract is reviewed

1. Preserve the archived two-meal counter scene and its separate-process
   accepted-save and no-repeat-payment witness.
2. Test narrow 2/3 and wide 4/5/6 meal components at full and short durable
   stock, with one real approved mixed basket. Report the meal count separately
   from basket size and test without a feed as a distinct configuration.
3. Test an interruption after only some pieces are presented, an interrupted
   final handoff, and pending/settled cold reopens. If presentation is batched,
   validate all goods against the frozen order before one economic settlement:
   no partial economic debit, duplicate till credit or incremented completion
   from visual staging alone. Preserve any legitimate already-paid result.
4. Lane D owns presentation. Lane A owns progression and save composition;
   Lane C handles authorized tender contract; the shared legacy market code
   needs a reviewed integration owner. Keep this witness isolated until A
   approves sequencing. No basket mix, price or payout policy is chosen here.
