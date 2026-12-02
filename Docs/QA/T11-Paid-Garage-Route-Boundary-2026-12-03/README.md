# Camp Move: paid garage route boundary

The [exact #117 merge-preview route function](https://github.com/ksolo21-web/HAVENLINE/blob/5b05f3c58eff08c098fa0849c4b7849f1d84fb24/HavenlineLevel1/field_camp_layout.gd#L306-L333) checks routes across owned movable buildings. Its route grid omits the paid garage footprint, even though direct placement clearance and vehicle-offer routing include it. Thus a placement that does not touch the garage can still get optimistic route approval.

The script copies that Godot AStarGrid2D function verbatim and adds a second extracted function with a paid-garage footprint expanded by actor radius. Synthetic constrained geometry keeps the cooker body and its loading side clear of the garage while the garage partitions the route. Original approves the split; proposed grid rejects it. Both accept a passable paid path and the unpaid control. A gap too narrow for the actor is also rejected. Godot 4.7.2: **9/9 assertions**.

This proves the omission and counterexample in the route evaluator, not that this artificial footprint can be created on the shipping map. Before editing the live check, reproduce using an actual paid garage/perimeter and deployable movable structures; verify fixed geometry, both gate approaches, and existing valid Camp Move positions. Existing save restore also calls route validation: prove an already-played paid-garage save still opens, or handle legacy placement explicitly. No production or PR changes.

Run in a fresh Godot 4 project with `godot --headless --path . --script route.gd`. The probe uses no save or art assets.
