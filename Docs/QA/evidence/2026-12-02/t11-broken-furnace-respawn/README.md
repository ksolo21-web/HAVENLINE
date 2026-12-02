# Destroyed furnace: ordinary healing vs. defeat recovery

Native Godot 4.7.2 headless at a fixed 60 simulation ticks/s. Source 461084002b78869c1d655f056ad278adc9cdf652; HavenlineLevel1 tree 98452ed03810338e1c18132a50ea97e09cb99bc2 matches PR #117 at 2d0dc493. Tests use disposable saves with paid camp prerequisites. Damage is applied through the native raid and player hit handlers, with attacker damage and locations staged; this does not measure live combat difficulty.

- Lit control heals a wounded player at camp. Zero-HP furnace extinguishes the fire and disables that same ordinary healing.
- The native defeat checkpoint in both cases retains 5 carried wood, 1 carried stone, 1 banked stone, and the original paid furnace. Cold boot resumes the fall from 0 HP. The native respawn restores 30/30 HP at the same camp location in both cases without a repair fee or a change to those test supplies.
- A second cold boot retained full health, the original supplies and furnace condition. In the broken branch the fire remained off. This is a health recovery distinction, not a claim that furnace destruction has no consequences.
- 20/20 characterization checks in six launches. No game balancing or runtime changes. If defeated recovery should not bypass the loss of ordinary healing, set a clear fallback rule for the broken-furnace state without stranding the player. Keep permanent loss, terminal penalty or rebuy clauses separate; no new rule was assumed here.

Run `bash run.sh /path/to/imported/HavenlineLevel1`; repeat with `--broken`.
