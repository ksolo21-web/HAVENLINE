# Exact garage geometry follow-up

This source-derived 2D grid narrows the prior synthetic split-route probe. It does not run the playable scene, check candidate placements, or validate returning saves.

- Stage-three court: XZ `[-10,-9,10,5.4]`; player radius 0.31 m; 0.25 m Camp Move route grid.
- Garage placement envelope: X `3.69–8.01`, Z `0.20–5.40`. It borders the south fence only and does not itself partition the court.
- The actual player colliders are two side walls and the door when closed. The rear stop is on the truck-only layer, not the player layer. Garage placement clearance uses its larger envelope; do not equate that to physical route collision.

| Garage-only grid from the normal routing seed | South gate approach | East gate approach | Sample inside bay |
|---|---|---|---|
| Garage unpaid | Reachable | Reachable | Reachable |
| Paid, closed player-collider geometry | Reachable | Reachable | Reachable |
| Whole placement envelope marked solid | Reachable | Reachable | Not reachable |

The inside-bay sample is `(5.85, 1.25)`. The grid expands garage solids by the same 0.35 m as Camp Move's owned-building obstacles and uses the authored gate goals. It does not model furniture, dynamic vehicles, fences outside the court, or native collision contacts. The sample is only a counterexample to treating the entire envelope as equivalent to the player's colliders, not evidence of a shipped gameplay defect.

Use actual collision state when checking real paid-garage routes. Before landing any stricter validation, require a reproducible native relocation with occupied space, a valid detour control, and cold reopen of a legal older layout.

Exact sources: [garage colliders and footprint](https://github.com/ksolo21-web/HAVENLINE/blob/5b05f3c58eff08c098fa0849c4b7849f1d84fb24/HavenlineLevel1/field_snow_truck.gd), [stage bounds](https://github.com/ksolo21-web/HAVENLINE/blob/5b05f3c58eff08c098fa0849c4b7849f1d84fb24/HavenlineLevel1/field_environment.gd), [grid](https://github.com/ksolo21-web/HAVENLINE/blob/5b05f3c58eff08c098fa0849c4b7849f1d84fb24/HavenlineLevel1/field_camp_layout.gd), [radius](https://github.com/ksolo21-web/HAVENLINE/blob/5b05f3c58eff08c098fa0849c4b7849f1d84fb24/HavenlineLevel1/layout.json).
