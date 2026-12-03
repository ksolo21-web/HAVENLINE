# QA reopen note — Havenline 0.10.7 playground (T03, T07, T08, T09, T10)

**Author:** Warden (review only; no game-code fix, no self-approval, no remote write)  
**Recorded:** 30 Nov 2026, America/Detroit (EST, UTC-5)  
**Scope:** 0.10.7 playground fix pass only  
**Disposition:** The named approvals are **reopened**. They are not current final approval under the forward standard.

## Branch custody

Alfred asked for this note on `alfred/t10-0107-fixes-2026-11-30` (never `main`). After `git fetch --all --prune` and `git ls-remote --heads origin` on 30 Nov 2026 at about 08:40 EST (America/Detroit), **that branch does not exist** on `origin` (`https://github.com/ksolo21-web/HAVENLINE.git`), in this clone, or in the other HAVENLINE worktrees on this box. No tag or branch carrying a Forge 0.10.8 candidate exists either.

This note therefore lives on local branch `warden/qa-0107`, created from `origin/review/t10-playground-feedback-2026-11-30` at:

- SHA: `7b6d3c82e341547224e135ea30f597dc1e9937bf`
- Subject: "Show the actual Android build version in the launch report"
- Committer time: 30 Nov 2026, 06:12:34 EST (America/Detroit) (`2026-11-30T11:12:34Z`)

That review tip is the 0.10.7 playground Kaleb tested (version code 17, package `com.kaleb.havenline.playground10`). Nothing here was pushed.

`origin/main` remains `a4e643aeb563b6f9cfda8b840c0651d13326eec8` ("Record verified whole-game plan publication", 27 Nov 2026, 08:14:02 EST, America/Detroit). The forward acceptance files are on `main` only. `REFERENCE_ACCEPTANCE_STANDARD.md` was introduced in `43d300a8872a421f4306e4b254d05d646c266ab3`. That commit is **not** an ancestor of `7b6d3c82`. The 0.10.7 review branch does not contain `Docs/Production/REFERENCE_ACCEPTANCE_STANDARD.md` or `REFERENCE_ACCEPTANCE_POLICY.json`. Citations below are to `origin/main` at `a4e643ae`.

Issue facts below are taken from `/workspace/havenline-audit/0107-issue-audit.md` (read-only audit of Kaleb's Fold7 0.10.7 report) and from the completion records in this repository.

## The bar that now applies (quoted from main)

Machine-readable authority: `Docs/Production/REFERENCE_ACCEPTANCE_POLICY.json`, `policy_id` `havenline-reference-acceptance-2026-11-27`, `effective_date` `2026-11-27`.

From `Docs/Production/REFERENCE_ACCEPTANCE_STANDARD.md` on `origin/main` (`a4e643ae`):

- Lines 10–11: "Final reference-sensitive comparison — Every applicable dimension at least 9.9, unrounded, with complete evidence." Existing final visual/reference gates "keep the stronger exact-10 rules": "every mandatory dimension for C1, C2, C3, C4, C5 and C11 must equal 10.0."
- Line 12: "Other mandatory specialist dimensions — At least 9.5 unless a named requirement is stronger. A matched-reference dimension in another specialist review still requires at least 9.9."
- Line 13: "Concrete functional, security, performance, audio, device and ownership requirements — Every applicable mandatory check passes using the required evidence. Scores cannot compensate for a failed check."
- Line 14: "Missing or unreviewed evidence — BLOCKED for approval. Never assign a passing score to an untested area."
- Line 16: "The strongest applicable requirement controls. … There is no averaging or upward rounding. Each required dimension is evaluated separately…"
- **Line 18 (reopen clause):** "A newly discovered defect reopens the affected approval."

The same reopen rule is in the policy at `interpretation.exact_10_meaning` (line 69): "A later defect reopens the affected approval." The policy also sets `final_acceptance.reference_minimum_dimension_score` 9.9, `exact_score` 10.0 for critic IDs C1–C5 and C11, `forbid_averaging` true, `require_unrounded` true, `all_mandatory_checks_pass` true, and `missing_evidence_disposition` `BLOCKED`.

### Discrepancy between the briefed bar and these files

The briefed bar and the files on `main` agree on the floors (reference-sensitive dimensions ≥ 9.9 unrounded; C1–C5 and C11 exactly 10; other mandatory specialist dimensions ≥ 9.5; every mandatory check passes; evidence bound to the exact candidate; no averaging). These differences are still worth recording:

1. The standard (line 16) forbids "averaging or **upward** rounding." The brief said "no averaging or rounding." The policy's `require_unrounded` is the stricter of the two and is the one that is enforced.
2. The standard (line 12) raises any matched-reference dimension in an otherwise non-C1–C11 specialist review to 9.9, not 9.5. The brief did not restate that clause.
3. Policy `reference_sensitive_critic_ids` and `exact_score_critic_ids` are both C1–C5 and C11. The standard (line 16) says the strongest requirement controls, so those critics must be exact 10.0, not merely 9.9.
4. The standard (line 9) allows interim checkpoints at 9.5 that "cannot close a reference-sensitive task, authorize integration or become final approval." The brief did not mention interim records.
5. "Evidence current and bound to the exact candidate SHA" is specified more tightly in the standard (lines 30, 36, 50): full candidate commit, current policy ID and SHA-256, raw independent review hash, and "stale/missing bindings and interim dispositions cannot approve a task." Repairs invalidate the affected reviews and require fresh evidence.
6. The standard (line 16) says the 9.9 floor does not lower `REFERENCE_FIDELITY_STANDARD.json`, `SHIPPING_VISUAL_APPROVAL_POLICY.json`, `REFERENCE_STYLE_LOCK.json`, or any other stricter requirement.

None of those differences weaken the reopen below.

## Verified approval records

All six records exist on both `origin/main` (`a4e643ae`) and this 0.10.7 review tip (`7b6d3c82`) at the paths named here. Scores and rules were read from the files, not from memory.

| Task | Path | Status | Score / rule | Candidate / source | Device scope | Dates |
|---|---|---|---|---|---|---|
| T02 | `Docs/Production/T02/verified-completion.json` | `PASS` | **`score`: 9.0** (unrounded). No `acceptance_rule` field. `minimum_intermediate_score` 9.0, `target_score` 10.0. | `source` `96f8d396a5015e136c590dc496214a689adb1e43` | `physical_phone_tablet_native_4k60_verified`: **false** (top-level). `later_regressions_reopen_this_task`: true. | `verified_on`: 2026-09-10. No `approved_at`. |
| T03 | `Docs/Production/T03/verified-completion.json` | `PASS` | No overall score. `acceptance_rule`: operator `>`, threshold **9**, unrounded, no averaging, target 10. Title: "Fences, gates and navigable work lanes." | `accepted_gameplay_source` `e1e7bb2d68d1d53025d1242011ad4c885f08c307` | `physical_phone_tablet_native_4k60_verified`: **false**. `later_regressions_reopen_this_task`: true. | No `verified_on` / `approved_at` in this file. |
| T07 | `Docs/Production/T07/verified-completion.json` | `PASS` | No overall score. `acceptance_rule`: operator `>`, threshold **9.0**, unrounded, no averaging, target 10.0. Title: "Havenline Simple Control & Context Director." | isolated `0a30dc0859541626eb6aa9a9bb749abc93dcb355`; integrated `94b3f6c5097356a3857ebd13a77fb1e316eb06ae` | `scope_limits.physical_phone_tablet_native_4k60_verified`: **false**. Notes say physical 4K/60 remains T68/T69. | No `verified_on` / `approved_at` in this file. |
| T08 | `Docs/Production/T08/verified-completion.json` | `PASS` | No overall score. `acceptance_rule`: operator `>`, threshold **9.0**, unrounded, no averaging, target 10.0. Title: "Visible inventory, physical carrying and transfers." | `accepted_source` / `integrated_source` `9d56ea8ae972d0a0705ff8b985e13fab31dde493` | `scope_limits.physical_phone_tablet_native_4k60_verified`: **false**. | No `verified_on` / `approved_at` in this file. |
| T09 | `Docs/Production/T09/verified-completion.json` | `APPROVED` | No overall score. `acceptance_rule`: operator `>`, threshold **9**, unrounded, no averaging, `zero_mandatory_defects` true. Title: "Harvesting and automatic acquisition." | `candidate_commit` `5415d85838ecf4bea8b3c71662072670e61797a0` | `scope_limits.physical_phone_tablet_native_4k60_verified`: **false**. | No `verified_on` / `approved_at` in this file. |
| T10 | `Docs/Production/T10/verified-completion.json` | `APPROVED` | **`score` / `minimum_mandatory_dimension_score`: 9.350213966238757** (unrounded; often paraphrased as 9.35). `acceptance_rule`: operator `>`, threshold **9**, unrounded, no averaging, `zero_mandatory_defects` true. Title: "World Transformation Framework." | `candidate_commit` `eba0107def258824549fb10d81785290d0c81d97` | `scope_limits.physical_phone_tablet_native_4k60_verified`: **false**. | `approved_at`: `2026-09-21T14:35:08.454169Z` = **21 Sep 2026, 10:35:08 EDT** (America/Detroit, UTC-4). |

### Flags / what could not be found

- T03, T07, T08 and T09 have **no overall numeric score** in `verified-completion.json`. Their reopen is not a score-floor failure; it is the line-18 defect rule plus, for all six, stale `> 9` rules and unverified device evidence.
- T02 has no `acceptance_rule` object. The old `> 9` / 9.0-intermediate rule is visible as `minimum_intermediate_score` 9.0 together with the later tasks' explicit `acceptance_rule`.
- No completion record on these branches binds a 0.10.x playground APK SHA, a Fold7 run, a combined T01–T10 performance pass, or an owner sign-off for the ten-task block. That absence is recorded, not assumed away.
- Kaleb's Fold7 0.10.7 report is not stored verbatim in the repo. The contradictions below use the 30 Nov 2026 issue audit and the playtest checklist already paraphrased in `Playtests/T10-Feedback/README.md`.

## Why T02 and T10 fail the current numeric bar (they predate it)

The standard is effective 27 Nov 2026. T02 was recorded on 10 Sep 2026. T10 was approved on 21 Sep 2026, 10:35:08 EDT. Both predate the 9.9 / exact-10 standard.

- T02's recorded score is **9.0**. That is below 9.9 for reference-sensitive dimensions and is not an exact 10 for C1–C5 / C11. Under the current standard it cannot remain a final approval on score alone, even before Kaleb's device report.
- T10's recorded score is **9.350213966238757**. Same failure. The file still carries `status: APPROVED` under the old `> 9` rule.

## Why T03, T07, T08, T09 and T10 are reopened

Per the standard, line 18: "A newly discovered defect reopens the affected approval." Kaleb's Fold7 0.10.7 report contradicts those approvals. Mapping from the 30 Nov 2026 audit:

- **T03** (navigable work lanes) — audit issue 5: the player gets stuck between a conveyor and the fence.
- **T07** (context director) — audit issue 3: deposit / payment only works on one exact spot.
- **T08** (inventory and transfers) — audit issue 6: transfer glitching (speed is to be kept).
- **T09** (harvesting) — audit issue 4: rocks no longer visibly break into stones.
- **T10** (world transformation) — audit issues 3 and 7: the vehicle plot is blocked by the garage; a bought survivor does not help on the first frame; machine spawning hitch / pop.
- **Performance / device checks** (standard line 13; audit issue 1): glitching and lag, worst at startup and on busy screens. Every record above still has `physical_phone_tablet_native_4k60_verified: false`. Missing device evidence is BLOCKED (standard line 14). T01–T10 are not verified on the Fold7, and there is no combined ten-task performance pass or owner sign-off.

The earlier desktop "verification" of the 0.10.3 feedback fixes was headless (`--headless --fixed-fps 60`). The 0.10.3 scripts did not actually load on the phone until the 0.10.5 sparse-index repair. **0.10.7 is the first device verdict on those fixes**, and it reports that most of them did not work on hardware.

T02 is not in the contradiction list above, but its 9.0 score is already below the current bar. It is not treated as a current final approval.

## What this note does not do

It does not change `verified-completion.json` status fields, does not merge to `main`, does not push, and does not approve or waive any candidate. Acceptance tests and a Fold7 device-check spec for the seven issues are added beside this note on `warden/qa-0107`. Forge's 0.10.8 build, if and when it exists, must be gated against those tests and against the current standard at the exact candidate SHA.

## Addendum — startup frame cap (30 Nov 2026, 8:59 AM ET)

Coordinator Alfred, 30 Nov 2026, 8:59 AM ET (America/New_York, EST), set a startup hitch rule that is **not** in `Docs/Production/PERFORMANCE_BUDGETS.json`: a loading screen is allowed, but once the player can move, no single frame may take over 50 ms. The 16.6667 ms `frame_contract.frame_time_ms` budget still applies to busy screens and steady play. This is recorded in `Device-check-spec.md` and enforced in `qa_0107_issue01_frametime.gd`.
