# T11 Camp Move review packet

Review scope: [PR #117](https://github.com/ksolo21-web/HAVENLINE/pull/117), first Camp Move placement slice only. This packet preserves the checked evidence from [run 46539412971](https://github.com/ksolo21-web/HAVENLINE/actions/runs/46539412971) before its temporary artifact expires on December 14 at 23:50 UTC. The gates to approve or merge remain separate.

| Evidence | Exact revision and result |
|---|---|
| Hosted CI | Head `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, game tree `98452ed03810338e1c18132a50ea97e09cb99bc2`. 146 passing checks: 29 placement (27 live, 2 cold), 53 camp raid, 20 camp controls, 22 movement/input, 22 gates. |
| Proposed merge | GitHub proposal `5b05f3c58eff08c098fa0849c4b7849f1d84fb24` and game tree `82afbc7218009de0909d50aee6d55bda24ace4ae`; separate local 29/29 placement run; not the hosted revision. |
| HUD candidates | [Back, warning, and live clearance overlay](https://github.com/ksolo21-web/HAVENLINE/tree/b376a4b131c6b65a1e0a4a4cd52212b1b4d498f2/Docs/QA/T11-Camp-Move-Three-Guard-2026-12-02) 53 checks across six scratch launches; not included in #117 or hosted CI. |
| Legacy T03 check | [Run 46539410082](https://github.com/ksolo21-web/HAVENLINE/actions/runs/46539410082) has no jobs; inherited YAML parse error also visible [on the original base](https://github.com/ksolo21-web/HAVENLINE/actions/runs/46524157002). Separate from placement CI; the workflow was not changed. |

## Reviewer checklist

- Confirm exact head and target revision. If either changes, rerun the focused placement and native regression commands on the proposed integration tree. The hosted report records the checkout, not later merges.
- Keep the inherited watchtower coordinate obligation explicit: `(8,3.5)` rejects on both the old base and candidate; the legal `(8,-3)` is positive proof in a disposable variant, not authorization to modify shared tests or clearances.
- For the three HUD safeguards, judge the combined candidate separately: a blocked Place press must not revive when space clears, a fresh Back must cancel input and retain the warning/captions, and restart must leave the ledger unchanged unless an intentional placement succeeded. Physical Android Back, device performance, and TalkBack remain unverified.
- This is not acceptance of the full T11 catalogue, destruction and rebuy, audio coverage, physical-device usability, or visual critic threshold. Formal Forge/Warden disposition remains pending; no next PR or merge is implied.

The archived `receipt.json` records the artifact SHA-256, run and game revisions, per-suite log hashes and check names. To verify again while the artifact is available, name a downloaded copy `run.zip` and run `python verify_artifact.py` in the same directory. No credentials, profile data, or private paths are retained.
