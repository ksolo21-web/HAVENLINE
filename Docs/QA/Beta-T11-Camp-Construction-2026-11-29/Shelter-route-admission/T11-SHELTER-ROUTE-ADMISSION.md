# T11 shelter conveyor admission: unchanged vs. changed routes

**Status:** QA boundary candidate, not wired to a shipping shelter or receipt. No approved shelter relocations or prices, build unlock, live save changes, or accessibility/physical-performance results.

The native conveyor indexes cargo by normalized distance along its installed path. Reusing an old progress value on a changed path can move cargo to a different physical location. The earlier same-rail proof does not address this case.

## Test and observation

- Source: Codex-derived Level 1 commit `cec9ec89096b4e2bfb7494456f6b4a0c06da8980`, Level 1 tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`, plus the isolated [optional footprint patch and fixture instructions](../Shelter-paid-belt-rebuild/T11-SHELTER-PAID-BELT-REBUILD.md). Godot 4.7.2 headless with fixed 60 simulation FPS, not device performance.
- Disposable all-eight paid lane profile, fixture SHA-256 `dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e`. Native settlement accounting deposits one tagged wood and one raw meat test token; automatic dispatch puts both in transit.
- A detached native route-planner instance retains the current receiver and uses a small synthetic obstruction at x/z (-5.156, -5.0). This is a routing contrivance, **not a sellable shelter or a camp relocation proposal**. It returns eight usable routes and all six service types, moving the wood, stone, meal-to-store and stored-meal centerlines. It does not rebuild live hardware.
- The changed graph returns **wait for freight** while wood and meat move at 9.91% and 8.78%. The installed graph, visible cargo positions, progress and persisted bytes do not change during the decision. An incomplete route proposal is **rejected**, not queued. The exact unchanged routes can pass this freight-specific check under load; the known valid shelter footprint changes the aisle cache only, preserving actual path arrays and cargo transforms.
- Native wood and meat arrive exactly once at distinct machines. With no more in-flight cargo, the very same alternate graph returns **eligible for recheck**. It is not installed, and this does not prove a remodel commit.
- [Result](result.json): 11/11. [Harness](traffic.gd) · [Runner](run.sh).

## Next gate

Keep “waiting for freight” distinct from invalid layout and from paid construction. For a real route-changing remodel, build a bounded drain mode that holds only new dispatches while existing loads finish, handles backed-up receivers without hanging, and releases the hold on cancel or focus interruption. Revalidate occupancy, route signature, receiver and warehouse eligibility immediately before any paid handoff. Frontier cases still open: complete hardware envelope, real shelter-size alternative, native debit/persistence, interruption/reopen of drain, and accessible visible cues. In the meantime the isolated T11 work can advance without touching Codex or production.
