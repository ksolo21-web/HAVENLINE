# Independent weapon-speed planning review

**PASS — 10/10 for documentation and bounded reference analysis only.** All 19 mandatory checks passed after repairs. No known documentation defect remains. Native speed values, runtime implementation, motion/audio/device acceptance, task activation and remote publication remain unapproved.

Reviewer: `/root/requirements_critic`, independently of the builders. Planning base: `55587c587bd3f004c8abcb246c7df541729e2087`. Read-only gameplay source: `fad3af0a45e94262737077ae513827b5042adb41`.

The exact reviewed payload contains **24 files: 5 modified documents and 19 additions**. Its sorted path/length/SHA-256 manifest digest is `dfe702728ddf2f76f765875026e3df4ef976a203fe20c7df60f05cf8beaa4ac2`. All individual file identities are retained in `INDEPENDENT_REVIEW.json`; review files are excluded from self-reference.

## Outcome and limits

The plan correctly makes real angular-speed progression a T21 requirement for designated standard-lead equipment tiers. It separates speed from weapon count, reach and damage, preserves the current T06 actor exception and other kits, and leaves unknown native targets open. It captures the coupled pose/sweep/caller/rollover clock, phase continuity, hit guards and exact-once committed ownership instead of treating this as a cosmetic tween.

The source frames show one axe before and three after. The published fits are descriptive recording-time estimates: approximately 0.8849 seconds per revolution before and 0.8565–0.8613 across the stated longer-window models afterward. Projection, movement, repeated heads, occlusion and source editing prevent these from establishing exact native tiers or an upgrade-caused native rate. This report reviewed actual frames/contact sheets and numerical/source evidence; it does not claim uninterrupted playback or audio listening.

## Dimension scores

| Documentation/reference-analysis dimension | Score |
|---|---:|
| owner requirement and scope | 10 |
| current authority and actor boundaries | 10 |
| authentic task mapping and dependency preservation | 10 |
| rotation contact and phase requirements | 10 |
| payment save and legacy requirements | 10 |
| reference observation and uncertainty | 10 |
| measurement reproducibility and custody | 10 |
| future acceptance and evidence gates | 10 |
| non disruption and historical preservation | 10 |
| links structured data and source identities | 10 |
| status honesty and resumption | 10 |

Scores apply only to the named bounded scope. Runtime/reference-match implementation score: **unverified (null)**. Every mandatory runtime gate remains required; a document pass cannot promote it.

## Actual verification

- Independently checked all **37** core source identities and **6** reference Git identities against pinned blobs and SHA-256 values.
- Recomputed both original video hashes. Verified **135** cached frame hashes, independently re-decoded original B indices **298, 582 and 665**, and confirmed pixel-exact crop equality.
- Checked original decoded PTS for all **44** input rows over **34** distinct frames and independently reproduced their pixel-derived centroids with **zero coordinate error**.
- Executed numerical recomputation from the final inputs/script; the complete computed JSON exactly matches the published measurements. Inspected all five published evidence images, including the 28 consecutive displayed frames and rejected/corrected selections.
- Verified all **13** reference files match staging bytes and all **12** manifest payload entries match size/hash.
- Verified **16** unique WS requirements and **33** authentic task mappings. T21 remains LOCKED with its original five prerequisites. C5 and stronger current final acceptance gates remain intact.
- Verified only T09/T21 scope-override entries changed, while override metadata/order remain intact. All historical crosswalk content is preserved through three insertions and all 80 original headings remain identical.
- Verified 12 named protected files remain unchanged, no runtime/workflow paths or deletions are present, and operational `.github` remains absent. All 12 changed/new JSON files parse; all 448 relative Markdown paths resolve; `git diff --check` passes.

## Rejected findings and repairs

### F01 — repaired and retested

Location: `Docs/Production/WeaponSpeed/2026-11-28/CHECKPOINT.json`. Found by: requirements_critic.

Completed item said the timing audit is published separately while publication was pending.

Actual final wording says both original videos are identified and timing evidence is tracked separately; publication_at_document_freeze retains PENDING and expected parent555.

### F02 — repaired and retested

Location: `Docs/Production/WeaponSpeed/2026-11-28/reference/source-bindings.json`. Found by: root; independently verified by requirements_critic.

REFERENCE_VIDEO_LOCK source was initially pinned to local-only art commit f863.

Final binding is fad3af0a45e94262737077ae513827b5042adb41, blob3e6dca9e74916419024ec67a0aec63c8fa0b762d and SHA256e26c8b9eef9e403965d324fb32192f74ee9dc97dbdb1d1f202a163826cdae9b0, verified against exact Git bytes.

### F03 — repaired and retested

Location: `Docs/Production/WeaponSpeed/2026-11-28/reference/README.md`. Found by: requirements_critic.

Pattern recurrence was said to be divided by head count, leaving period versus frequency ambiguous.

Final README states both unit-correct transformations. Its refreshed manifest hashes match. Numerical script/inputs/results did not change; numerical output reproduces exactly.

## Mandatory checklist

| ID | Result | Evidence |
|---|---|---|
| D01 | PASS | Owner speed-up requirement recorded as actual per-weapon angular speed; count, reach and damage remain separate. |
| D02 | PASS | Exact native tier values, designated tier mapping, runtime implementation and owner/runtime approval remain explicitly unresolved or pending. |
| D03 | PASS | All 16 IDs WS01–WS16 are unique, ordered and explicitly PENDING_RUNTIME_EVIDENCE with approval_allowed=false. |
| D04 | PASS | All 33 linked task IDs exist in the canonical graph; T21 remains LOCKED with T06/T07/T08/T09/T13 direct prerequisites. |
| D05 | PASS | Newer T06 addendum was read from planning555: standard-lead orbit exception, distinct new lead kits, survivor tools and Tumbler Launch/3s cooldown are preserved. |
| D06 | PASS | Shared clock, pose/sweep/substep/rollover coupling, phase continuity, monotonic turn IDs, accepted-hit guards, tool switches, fences/gates and relocation cases are captured. |
| D07 | PASS | Committed equipment receipt, partial/failed/interrupted/duplicate payment, survivor-assisted payment, idempotent reload and legacy paid axes ownership are captured. |
| D08 | PASS | Original A and B SHA-256 values independently computed from the actual files; both match the published identities. |
| D09 | PASS | 37 planning/runtime source bindings and 6 reference Git source bindings independently match exact blob and SHA-256 identities. |
| D10 | PASS | 135 cached frame SHA-256 identities checked; three independent original-B re-decodes at indices 298, 582 and 665 are pixel-identical to the bound crops. |
| D11 | PASS | All 44 input rows over 34 distinct frames match original ffprobe PTS and crop hashes; independently recomputed ROI centroids have zero coordinate error. |
| D12 | PASS | Final measurements.json exactly reproduced using the final script and inputs. Apparent model fits, sensitivity, alias stress and native timing uncertainty are honestly separated. |
| D13 | PASS | Actual five published evidence images inspected, including all 28 consecutive displayed frames, accepted point sheets and preserved rejected/corrected selections. No continuous playback or listening approval claimed. |
| D14 | PASS | All 13 copied reference files match staging bytes; all 12 payload entries in the reference manifest match length and SHA-256. |
| D15 | PASS | Only T09/T21 override entries changed; metadata/key ordering preserved. Historical crosswalk content is preserved by exactly three insertions; all 80 original task headings remain unchanged. |
| D16 | PASS | Five tracked document changes and 19 additions only, all under AGENTS.md/Docs/Production. No production runtime/workflow path changes or deletions; 12 named protected files unchanged; operational .github absent. |
| D17 | PASS | All 12 changed/new JSON files parse; all 448 relative Markdown paths resolve in the final repository; git diff --check passes. |
| D18 | PASS | Current acceptance policy hash matches; C5/action review, full motion/listening, performance/accessibility, device/release and independent fix/retest gates remain required at their proper stages. |
| D19 | PASS | Checkpoint publication wording and frequency/period wording defects repaired and retested; pending-publication snapshot and live ownership boundary are explicit. |

## Resumption

The next implementation work is to resolve native period provenance and designated tiers, resolve live gameplay ownership, then implement the shared profile and focused purchase/contact/save tests. The current document cannot certify a playable speed-up, runtime animation, audio, balance, physical-device behavior or main integration. The existing draft-PR publication remains a separate readback gate.

The report preserves the source-bound point revisions and the three repaired documentation findings. Any changed payload or new defect reopens the affected review.
