# T11 | Recheck shelter occupancy at the payment boundary

**Scoped safety prototype.** In the exact [cec9ec89](https://github.com/ksolo21-web/HAVENLINE/commit/cec9ec89096b4e2bfb7494456f6b4a0c06da8980) Level 1 field, a new shelter may be previewed with the proposed footprint still navigable. A clear preview is not proof the site is still clear when payment is ready. Recheck current occupants before the final transaction and do not publish a solid footprint for a preview or pending state.

The tested 2.78 × 2.54 m hull is the prior reinforced placement, centered at (-3.50, 2.325). The fixture uses a disposable copy of the genuinely built and rescued camp (SHA-256 `305b823e3a86d53628301a2261e663e030b22dbc22b2bed38991e1e56a5ff226`), not a user's save. The occupancy probe uses a circle-to-rectangle distance, including the player's .31 m radius plus .07 m allowance, the survivor's .25 m radius plus allowance, and the field's existing scale factor for active wolves. It does not square-expand corners and accidentally block someone already clear around the diagonal.

| Verification | Result |
| --- | ---: |
| Native player, rescued survivor and live wolf positioning; overlap, corner, release and read-only checks | 13/13 |
| Separate native touch route; preview/pending stays traversable, fresh commit probe denies occupancy, and clears on retreat | 4/4 |

The positional run moves actual actors to controlled points with simulation held. It reports both simultaneous occupants, catches edge overlap where actor centers are outside, and verifies all original transforms, route instances, inventory and save bytes remain unchanged when done. A separate native input run keeps ordinary field simulation running; it walks a real player into and back out of the proposed footprint using touch input. The proposed commit-time check then changes from clear to denied and back. This run makes no claim that background gameplay cannot save unrelated progress.

This does **not** install a live Build button, charge resources, treat geometric eligibility as fully approved, or make an ownership write. For actual integration, go from clear, permitted site, to final occupancy and delivered/unreserved-stock verification, to a single durable T10 receipt; only then expose the collision and both route-map registrations. On shortage, interrupted write, or occupied ground, preserve the old routes and balance, with no partial footprint. This round covers the player, rescued survivor and active wolves only; test restored overlap, other companions, vehicle occupancy, and scope of closing out after an interrupted transaction separately. Prices, higher-tier benefit and release remain open.
