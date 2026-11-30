# T12: paid rescue and first worker delivery on unmodified source

**9/9 ordinary-input assertions plus 1/1 cold-reopen check passed.** The separate
worker-path run copied the genuinely earned [starter-storehouse save](STORE-AND-COOKER-DIAGNOSIS.md).
It used the unchanged full prospective native project at
[`cec9ec89096b4e2bfb7494456f6b4a0c06da8980`](https://github.com/ksolo21-web/HAVENLINE/tree/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1),
no cooker patch, no placed actor, no seeded goods, and no forced worker actions.
Godot 4.7.2 headless; no engine warnings/errors in either run.

The player used the south gate, gathered enough carried wood from live contacts,
walked to the rescue floor, and paid the eight-wood rescue cost once. The worker
was actually rescued and alive. After the player moved back into camp and out of
the way, the worker delivered one tracked wood token to the storehouse. A separate
process restored the same sole worker-delivery token, exact paid rescue amount,
and matching warehouse stock, with no second credit. The ending in-memory receipt
was `wood-91`, with five total stored wood, not a claim that all stock belonged to
the worker. The route took 30.47 simulated seconds from the returning storehouse
profile, not a human-time or device-performance benchmark.

This run and the [direct first-sale run](FRESH-ROUTE-FIRST-SALE.md) are **separate
branches from the same earned starter storehouse**. They do not certify a single
continuous worker-assisted sale, later production or shelving choices, or any
newly assigned campaign level. Other paths, T14 save mapping and approval are open.

Reproduce by importing the pinned native project in Godot 4.7.2, copying a
genuinely earned storehouse profile to a new marked temporary directory, and
running `fresh_rescue_worker.gd` with the disposable-profile flag and isolated
XDG directories. Relaunch with `--worker-reopen`. No owner save is used.
[Machine-readable witness](worker-route-evidence.json).
