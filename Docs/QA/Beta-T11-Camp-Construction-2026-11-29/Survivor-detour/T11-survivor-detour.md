# T11: native survivor movement detours around the reinforced shell

The earlier [aisle graph test](../Closed-shell-aisles/T11-closed-shell-aisle-routing.md) found a shelter routing gap. This test drives the actual survivor movement controller toward a fixed destination on the opposite side of the closed shell, recording each position after each tick. The same staged paid camp and exact starter/reinforced assets remain pinned.

| Native controller route | Distance | Steps inside shell | Result |
| --- | ---: | ---: | --- |
| Original routing, west to east | 3.64 m | 48 | Reached by clipping straight through the building |
| Matching shell in temporary aisle graph, west to east | 6.48 m | 0 | Reached using a detour; minimum center-to-shell distance 0.332 m |
| Matching shell, east to west with laden gait | 6.44 m | 0 | Reached using a detour; minimum center-to-shell distance 0.333 m |

This is an actual engine movement-controller test, not animation footage, an autonomous rescue/job, a paid cargo transaction, or a survivor with an otherwise valid ownership receipt. QA sets the start and destination once per leg, calls the native motor at 60 simulation ticks per second, and checks each resulting position with no repositioning in the middle of a leg. For the test only, the copy of the aisle graph is mounted on the actual network, then the original graph and actor transform are restored. The audited primary save bytes, inventory, eight active lines and six stored service positions remain unchanged.

[38 passed checks and exact movement observations](survivor-walk-receipt.json). Use the same pinned paid setup as the [earlier aisle test](../Closed-shell-aisles/T11-closed-shell-aisle-routing.md), with the four runner environment variables and `bash run.sh`. Four checks are new, covering the original crossing, empty outbound and laden return detours, and restoration. Still open: native worker job selection and a real cargo journey with the registered shell, routing without paid lines, physical device review, and live integration.
