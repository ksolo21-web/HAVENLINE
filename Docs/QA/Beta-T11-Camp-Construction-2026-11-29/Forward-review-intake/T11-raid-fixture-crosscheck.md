# T11 catalogue: current raid scene cross-check

The [existing native camp-raid fixture](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/tests/qa_camp_raid.gd)
ran in Godot 4.7.2 against the unmodified prospective Level 1 game
`cec9ec89096b4e2bfb7494456f6b4a0c06da8980`, tree
`a47b0d91aa80277e4fa1c35cafd237aa2d980082`. All 979 tracked project files were
matched to the Git tree before import. **53/53 fixture checks passed**, with no engine
errors in the included log. The fixture checkpoints stock and condition in a fresh
disposable profile and restores the final snapshot. It uses staged purchases/damage
and direct actor placement, not a fresh playthrough or cold device restart.

- The real wolves broke the east gate and attacked the furnace, which lost its
  healing fire. In the repeat raid, wolves broke the east-south fence and reached camp.
  Paid repairs closed the physical fences/gates and restored the furnace fire.
- The fixture injected heavy damage through the real site handler for the installed
  cooker, saw, drill and tower. Processing stopped and the disabled hulls cleared.
  Paid repair then restored the **existing** installations to service, with conserved
  expenditure in the journal. This proves the current scene behavior, not a new order
  at equipment Level 1. These tests document the existing path and must not be adopted
  as acceptance of reusing that path for destroyed equipment.
- No runtime changes. A proposed replacement test must retain the good fence/gate
  route; change only destroyed-equipment semantics after approval of the catalogue,
  base-tier purchase and lifecycle binding. Furnace loss penalty remains undecided.
