# Revised T08 ordinary pickup screen

**The reproduced pickup defect is fixed on `79fe2bf6a428d70dc69bfd0386186daa82f3fb17`.** I decoded the 90-frame, 960×540 film and compared its actual 180-tick renderer ledger with the pre-pooling baseline and the rejected prototype. In the revised film each of the 18 staged ground bundles starts a separate one-unit flight on the physics tick it leaves the floor. That also holds in the baseline trace. The rejected prototype had nine flights for the same 18 bundles. At ticks 34–36 in this film, all seven remaining ground bundles launch new flights. None joins an earlier flight.

The colored groups converge on the moving rack, then stream outward to the opened warehouse. The nearby paths overlap briefly at this zoom. Their directions and the mixed pack are visible; the per-tick ledger resolves the exact bundle count. Pickup launches span ticks 29–36 (0.48–0.60 s). The first warehouse departure is at tick 75 (1.25 s), the first shelf credit at 91 (1.52 s), and the last flight remains visible at 126 (2.10 s). Eighteen individual deliveries leave zero on the actor and exactly six wood, six stone and six meat stored. The independent same-type regression verifies six specific positions against flight-start coordinates. The film ledger itself records sequence/type/count but omits those coordinates.

All 855 active files matched the candidate Git tree. The staging harness preset the warehouse, actor start and typed ground drops. Ordinary touch and proximity drove pickup and drop-off. The silent 3.000-second, fixed-step movie samples every second physics tick at 30 fps. This verdict covers the under-budget pickup and the filmed depot route; worker footage, the remaining T08 requirements and full C2/C3/C4 grades remain open.

[Clip](/run/lock/havenline-beta-t08/revised-playback/lead-pickup-and-delivery.mp4) · [Renderer ledger](/run/lock/havenline-beta-t08/revised-playback/playback.json) · [Earlier rejection](Initial-pooling-screen.md)

Movie SHA-256 `3c19129a3132d5055b43d590a5360567613e5b052e103f4183cd1b2e5320b0ba`. Ledger SHA-256 `fe3a4b30a26dafa3fd02dc83a510a8f093659826e0b1db22c81dfa8b79cb5443`.
