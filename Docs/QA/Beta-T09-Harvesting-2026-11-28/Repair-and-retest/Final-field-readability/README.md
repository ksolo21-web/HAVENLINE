# T09 gathering feedback and adaptive combat

Every registered file in the tested project matched commit `c9f14d268c480e4f07e519877b90e1c7fa20768f`, project tree `5f449a9f4540e0d106fdeadb5ad986b7efef2552` (978 checked). All samples below are native game-engine runs recorded November 29, 2026 UTC. Screen configurations were simulated under Linux. Galaxy Z Fold7 hardware, hinge behavior, Android accessibility services and GPU timing were outside the scope of these checks.

## Gathering

A paid-camp save starts the character with its normal orbiting tool. Each of five independent replays positions one registered source in a clear area, lets the character hold position at the edge of the tool's range, and then uses the game's thumbstick to move closer. Timber and all four mining materials produced the following sequence.

| Source | Initial objective | After a complete missed orbit | Actual first hit |
| --- | --- | --- | --- |
| Tree | Chop wood | Move closer to chop wood | Chopping wood |
| Stone | Mine stone | Move closer to mine stone | Mining stone |
| Metal ore | Mine metal ore | Move closer to mine metal ore | Mining metal ore |
| Slate | Mine slate | Move closer to mine slate | Mining slate |
| Coal | Mine coal | Move closer to mine coal | Mining coal |

Both initial cues occurred at zero strikes. The working verb appeared on the first accepted physical contact. The rendered and accessible strings agreed. All fifty checks of stationary material guidance (five materials in ten display layouts, with Large UI) showed the full text inside the objective card. The fixture measured the real wrapping label, including available width and visible line count. The ore sequence shows neutral targeting, a spent orbit, and first physical contact.

## Combat and navigation

The adaptive replay uses the ordinary Storage tab, touch steering and two-finger zoom. The wolf inflicts real damage next to a physically struck quarry. A sustained-contact case stays at the quarry. In a second case the player runs to the wolf, so a previous tool strike can legitimately leave the camera.

Seven base screen ratios and three portrait rotations exercise ten distinct oriented rasters, including both Fold7 configurations. Sixty measurements cover the two views, control sizes and movement patterns. The compass is measured against the pixel silhouette of actual registered ore geometry and the projected tool-contact point.

The game composes its camera against visible HUD panels. Before-and-after pictures therefore have the same physical encounter and an intentional, small camera shift when the Storehouse indicator moves. Combat transitions, including continuing a wolf warning and threat-score selection across attacks and clearing them at death, retreat or sanctuary, were independently reverified on the previous revision. All encounter, music, HUD and camera sources for those behaviors match this revision. The active text source and its successful-contact notification changed.

The attached replay archive includes source-file bindings, all timestamps, scripts, game logs, stock and contact readings, individual native views, and the genuine paid return trip. The latter keeps a single Storehouse bearing while preserving the Build cooker progression heading and required stone amount.
