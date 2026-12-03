# Level 9 shared-lane component witness

Exact `_launch`, `_arrive` and `advance` bodies from [campaign candidate b3a9aaa8](https://github.com/ksolo21-web/HAVENLINE/blob/b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2/HavenlineLevel1/field_conveyors.gd#L190-L256). Run `godot --headless --path . -s run.gd` in a scratch copy. Godot 4.7.2: 7/7, no engine errors. Route state, velocity constant, inventory and receipt hooks are fixtures, not the gameplay scene.

Given an in-flight wood unit at 42%, a disconnected wood route and a valid stone route, stone waits without consuming stock. After restoring wood's route, wood arrives once, then one stone leaves the shelf and arrives. With no in-flight wood, the same stone route dispatches immediately. This shows the shared merge behavior, not that the current camp geometry permits a stone-only route. No gameplay behavior changed.

Cold acceptance still needed: use a legal move in an earned L9 profile, snapshot wood progress, stock, hoppers and delivery event counts, close while disconnected and reopen in a new process. Check the route is still disconnected with no second debit. If stone remains routed, verify the same wait behavior; otherwise report that layout condition separately. Reconnect through the normal Camp Move action, prove one delivery per packet, then reopen again before leaving L9.
