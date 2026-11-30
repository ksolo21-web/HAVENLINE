# T11 reinforced shelter: player movement against the closed shell

A continuous native touch-input sequence now reproduces the closed-door collision defect and the effect of the isolated hull. With the hull active, the avatar collided against it, reversed and took the exterior route left and back without hitting the new hull. With the hull disabled again, the avatar reached the intended destination behind the pictured closed door. The tests send real scene touch/drag/release events and step the existing native motor; they do not call its position setter along the legs or bypass physical collisions.

| Observation | Main run |
| --- | --- |
| Approach closed shell with held input | 13 hull contacts; stayed at least 1.00 m short of the interior target |
| Back away | 0.95 m of net travel from the blocked spot toward the outer aisle |
| Exterior left and return | Both entered the 0.31 m waypoint tolerance, neither hit the new hull |
| Disable hull and try again | Reached within 0.04 m of the interior target |
| Release | Touch released on each leg; initial coast up to 0.394 m; settled motion within 0.035 m |

The leftward leg brushed another native static body. This is **not** a clear full-width aisle certification, nor proof of tight stopping. The native release coast and perimeter brush should be checked in any integrated placement and reviewed at normal game zoom; the rehearsal does not alter movement tuning. This is not an entering door.

Both independent launches passed 32/32 checks each, including the 27 inherited fixture and shape checks.

[Exact machine observations](touch-receipt.json) · [Earlier player-shape sweep](../Closed-door-collision/T11-closed-shelter-collision.md)

Run `bash run.sh` with the exact imported runtime, paid fixture and assets described in the earlier witness; the same hashes are enforced. The reported results are headless physics, not rendered shots or device evidence. Fixture setup repositions the actor once before the sequence, disables unrelated settlement ticks and writes during it, and restores the actor and old flags afterward. The same native inventory and primary fixture bytes remained unchanged. The visual parent checks are inherited; the five new checks only verify this player route. No shipping collision, worker/animal routing, live purchase, open door, or T11 approval is implied.
