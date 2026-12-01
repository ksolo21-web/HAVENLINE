# World 1: exit criteria and recurring recruit audit

Pinned join: [draft #118 at 7a0f652c](https://github.com/ksolo21-web/HAVENLINE/tree/7a0f652c0e97229f71c8395ed9a401d083df94d5), including Compass L1–10 at `51c7c02c`. Both official data verifiers report `RESULT: PASS`. The supplemental audit reads both JSON files, reports their hashes, and asserts the exact gaps and fixture inputs. It does not run Godot or set gameplay policy.

## The loader needs an explicit exit contract

Only L1 and L50 have a structured `exit_requires`. L2–L49 have bills, demand counts and descriptions/acceptance guidance, but no structured exit predicates. The existing verifier deliberately accepts that draft shape. This is not proof the levels cannot be built or played once the loader exists. It means an implementer cannot rely on a present `exit_requires` object for these 48 rows, and an absent object must not mean automatic completion.

Recommended seam: make the approved common conditions explicit, with level-scoped purchase and eligible-order evidence, then add exceptions only where the design makes them mandatory. Keep QA-only checks (device timing, forced raids, interruption tests) separate from gameplay gates; never translate every acceptance sentence to a mandatory objective. Don't redefine Compass-owned rows without approval.

Concrete regression fixture: enter L50 with 18 genuine L49 orders already served and fund all four L50 work orders. With zero through 17 eligible L50 orders, no milestone. With all 18 eligible L50 orders, record the milestone once, retain the camp and keep World 2 travel locked. The 18 orders contain 98 items in aggregate; 98 delivered items are not a substitute for 18 eligible fulfilled orders. The fixture should include one unfinished L49 order and decide its credit at the boundary explicitly rather than counting it twice.

## The same recruit offer must work five times, but never twice for one milestone

At L6, 14, 22, 30 and 38 the data intentionally uses the same `survivor_recruit` offer ID for 8 wood per recruit. Planned roster goes from one to six. A global one-time receipt keyed by that offer ID alone would block the last four; allowing repeats without a level-scoped receipt would allow double charges. The pinned native settlement has one `rescued` boolean and an aggregate delivery counter, not these distinct workers.

Proposed acceptance: same-level repeat/two queued presses cost 8 wood once and produce one new worker; cold reopen before and after confirmation preserves the correct state; the next eligible recruit still works; L14's new worker performs its own job, not one credited to an older worker. Separately test recovery if someone dies before the next recruit. Keep the earned roster entitlement distinct from living workers and the replacement transaction; don't let replacing a lost worker silently consume the next milestone's one-time receipt or award a seventh slot. These are proposed tests for Forge, not implementation or migration.

Reproduce with `python3 audit.py PATH_TO_PINNED/Data/levels`. No changes to either draft data file, either PR, release criteria, runtime, or prices.
