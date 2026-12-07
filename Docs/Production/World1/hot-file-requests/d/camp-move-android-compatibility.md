# Review request: Camp Move with both Android drafts

This adds repeatable **test scripts and evidence only**. It does not apply
the candidate or change the live camp, shared input, workflows, or Android package.

## Exact inputs

- Active World 1: `d010cdb38d2d6857e9851cff9746bba1d5c68f1c`.
- Android draft [#160](https://github.com/ksolo21-web/HAVENLINE/pull/160) at
  `8d5a11522b2d506656acaadd1f137e296e89696d` and draft
  [#162](https://github.com/ksolo21-web/HAVENLINE/pull/162) at
  `79a0e6541988a07181a1a8534e8fefe42aa04b28`. Apply only their
  `HavenlineLevel1/` changes to the isolated active tree.
- Local candidate incorporates the Camp Move input slice from
  [#117](https://github.com/ksolo21-web/HAVENLINE/pull/117) and
  a separate local system-Back follow-up. It is **not** the hosted PR head.
  Tested Git blobs:

  | File under HavenlineLevel1 | Tested Git blob |
  |---|---|
  | field_hud.gd | `823246f2d11ba29900419ff80c65b4a0e0c13f4c` |
  | field_camp_dock.gd | `5404958ea473cdbe838e5657117860bbc861a63c` |
  | field_layout_hud.gd | `8b74fc0d7c8eaedaca9b3a0917f24ec565033230` |
  | field_camp_layout.gd | `1491aa6609d1eb233c0e307647d73352ee277586` |
  | field_opening.gd | `a30aecf32d23023482bd94a3eec816147f21beff` |

The last three blobs identify the local candidate; they are not provided as
production files here. Lane A owns the shared opening and layout HUD. Review
the candidate against this baseline, then hand back a reviewable integrated
source revision before re-running the two candidate-specific probes.

## Observations

| Desktop Godot 4.7.2, headless | Result | Scope |
|---|---:|---|
| System Back, prior quit-on-Back disabled | 14/14 | Injected notifications; Map and Camp Move release modal ownership correctly |
| Resize at 115% UI, held Place | 18/18 | 492×546 ↔ 360×840; old touch release cannot commit; fresh touch does |
| Existing full `tests/qa_camp_layout.gd` | 50/50 | Paid cooker, handheld meal, warehouse, sale and Level 2 gated equipment |
| Existing layout script, separate cold process | 4/4 | Moved fixtures, collision and paid history remain |
| Existing layout script on unchanged active source | 50/50 | Control only; does not prove the new Back route |

The joined full/cold stdout files had SHA-256
`a5486e5330d76db6d080d48ea6ed84361d963f6faac1c08ff9ffa2f8980ce833` and
`891323af088dd78393b9cb9da924871c086e6843ca4fd7840a1f000d6fe9422b`.
Logs had no errors or warnings. These are local simulation observations,
not independent visual scoring, OS-level Back delivery, a physical fold
transition, hosted merge checks, or release performance.

## Replay after source handoff

Use a fresh temporary XDG tree and a new guarded disposable test profile
per probe. The approved test-profile marker is documented by
`opening_save.gd`. Do not pass any real player save. Run with
`godot --headless --fixed-fps 60 --path <isolated-project>` plus:

- `--script res://tests/w1/d/qa_camp_move_back.gd -- --l1-disposable-profile=<profile> --prior-back-disabled`
- `--script res://tests/w1/d/qa_camp_move_resize.gd -- --l1-disposable-profile=<profile> --large-ui`
- `--script res://tests/qa_camp_layout.gd -- --l1-disposable-profile=<profile>`, then a second process using that same disposable profile and `--layout-cold`.

For release, verify on physical Fold7/Flip7 cover and inner screens and
record the exact APK/source with each test. Do not mark the GitHub proposal
green from this isolated composition.
