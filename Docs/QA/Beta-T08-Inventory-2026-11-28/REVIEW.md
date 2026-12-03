# First T08 inventory review candidate

T08 starts from the current Level 1 beta with the T07 interaction and vehicle work and the accepted T01 canopy. The published base is `1b3327655fd5c08b59f3f4a6b75cf6e35f3e3527`. The revised runtime is `79fe2bf6a428d70dc69bfd0386186daa82f3fb17`. The playing source matched all 855 provisioned Git blobs.

The GitHub preflight checked main `a4e643ae`, open planning PR 109 at `4bce3d6f`, the selected trial head `fad3af0a`, and the T07 handoff at `74521220`. The pinned resource, warehouse and conveyor art is recorded in the independent reference review. The older T08 task receipt belongs to the previous game project and has its original scope.

## Raw-material transfer

The first pooling prototype preserved inventory, but reused pickup paths too early. In the normal replay it showed nine incoming paths for 18 ground bundles. The independent screen found seven ground items disappear without a new visible path while the effect budget still had room. Its failed evidence is retained.

The revised runtime preserves separate origins when space is available. It reserves a path for each raw-material type that has not started moving yet. Intake combines same-material receipts under saturation. Departures wait for a free flight and commit to the destination on arrival. The player raw-material effect pool stays within 48 active flights. Idle nodes are reused for later flights.

- The same ordinary approach gives 18 visible pickups and 18 deliveries, with six wood, six stone and six meat in the warehouse at the end.
- The 52-bundle stream ends on frame 53 in both fixed-60-Hz runs. It uses 52 meshes on the baseline and 27 in the revised run.
- The overload fixture accepts 72 pickup requests while up to 30 departures are active. It reaches the 48-flight limit, then verifies cancellation, source custody and reuse on the next receipt.
- The warehouse tests check the current authored mesh height and actual displayed geometry. All six raw-material balances remain exact through the million-bundle overflow case.
- Five focused suites passed, including processor intake, 1,440 single-unit warehouse/plot arrivals and the 273-bundle durable bulk stream. All 95 simulated accessibility checks passed. The helper check verified autonomous timber and stone deliveries and a cold ledger restore.

The revised clip uses fixed 60 Hz simulation and draws every other frame into a 30 fps movie. It shows a scripted starting camp, staged loose resources and ordinary touch steering, pickup and deposit. The recorded timing applies to that isolated fixture. Task-wide C2/C3/C4, further helper and processed-goods transfer coverage, and the combined performance measurement remain open.
