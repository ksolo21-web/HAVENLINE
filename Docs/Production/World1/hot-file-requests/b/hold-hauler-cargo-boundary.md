# Paid Camp Hauler: cargo at zero HP

This is test evidence on the unchanged World 1 engine at
`d010cdb38d2d6857e9851cff9746bba1d5c68f1c`. It changes no targets,
health rules, rewards, or replacement behavior.

## Observed boundary

The regular and raiding wolf dispatchers currently resolve the primary
survivor, not the independent second worker. The Level 9 paid fixture
already supports the second worker and gives it separate health and
delivery history. Taking damage naturally was **not** tested.

The test uses the published Level 9 v18 paid checkpoint and one generated
wood drop. The real hauler takes the drop. The probe then sets the hauler's
health to zero **synthetically**, flushes the disposable journal, and
tries to deliver the log at the shelf. The current code correctly declines
delivery at zero HP; the carry token has one unresolved owner, does not
reappear on the ground, and is not in the shelf or either actor's credit
history. A new process retains that state. A separate living-worker
control delivers the wood exactly once at the shelf. The first survivor's
HP, receipts, and paid bills stay unchanged.

| Godot 4.7.2 headless | Result |
|---|---:|
| Native pickup, synthetic defeat, delivery hold | 6/6 |
| Separate-process custody reopen | 3/3 |
| Living native delivery control | 4/4 |

## Integration review request

Do not simply add the hauler to the existing target labels. The assigned
engine owner should wire actor-specific commitment and test an eligible bite
after player/pet priority and reach checks, including invalidated windup.
The design owner must choose when and how the downed worker's single held
item returns to an accessible owner, and approve separate replacement rules.
Do not automatically bank the item, give a replacement for free, transfer
the primary worker's paid identity, or strand the item permanently by
declaring this observation a finished policy. Replay loss, retry and cold
reopen against that approved rule before enabling the feature.

## Replay

Use Godot headless at 60 fixed FPS and an exact isolated checkout, a fresh
marked profile for each live/control run, and no player data. Run
`tests/w1/b/qa_hauler_cargo_hold.gd` with the game's
`--l1-disposable-profile=<profile>` guard. Capture the JSON payload printed
after `HAULER_CUSTODY `. On a separate process, pass that same profile and
`--layout-cold`, with the payload provided as `EXPECTED_CUSTODY`.
Use a fresh profile plus `--living-control` for the positive branch.
This proves no live hit, server state, physical Android input, or approved
worker recovery. Source fixture SHA-256 is enforced in the probe.
