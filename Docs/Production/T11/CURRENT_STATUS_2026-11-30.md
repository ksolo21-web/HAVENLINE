# T11 — current status (2026-11-30)

**Status: in progress.** Port T11 camp construction onto 0.10.8: HavenlineLevel1 on `alfred/t10-0108-save-regress-2026-11-30` @`301f835a`, per `Docs/Design/t11-vs-t10-reconcile.md` (`compass/t11-t10-reconcile-2026-11-30` @`190be1ac`, reconcile v4).

## Why the records conflicted

| Record | Says |
|---|---|
| `task-state.json`, `verified-completion.json` (approved 2026-09-22T15:55:31Z), `INTEGRATION_READY.json`, `DEPENDENCY_GRAPH.json` (before this PR), `WORKSTREAM_REGISTRY.json` lines 518/529 | APPROVED (HavenlineGodot, `havenline/T11-camp-construction`, candidate 6d53da9d, integrated 4059e159) |
| Build plan table and wave checkpoint (before this PR), `CRITIC_READINESS.json`, `WORKSTREAM_REGISTRY.json` lines 153–463, archived `SEQUENTIAL_REPAIR_PLAN` | PREPARED |
| `REPOSITORY_INDEX.md:43` | Notes the discrepancy |

The September approval covers the old HavenlineGodot integration and stays as a historical record. The current T11 work, `alfred/t11-camp-construction-2026-11-29` @`e3184e5b`, is built on pre-0.10.7 sources and must be ported onto the 0.10.8 HavenlineLevel1 foundation. Rows 1–13 of the reconcile doc ("T10 wins") come first. Shelters are cut (Kaleb, 2026-11-30).

## Changed in this PR

- The build plan table and wave checkpoint now say *in progress — port onto 0.10.8*.
- In `DEPENDENCY_GRAPH.json`, T11 has `current_work_status: IN_PROGRESS_PORT_ONTO_0_10_8` and a `status_note`. Its lifecycle `status` stays `APPROVED`, because `validate_migration.py` binds it to the September receipts. That approval does not cover the port.
- Not changed: `task-state.json`, `verified-completion.json` and `WORKSTREAM_REGISTRY.json`. These are historical receipts or protected authority. Normalizing the registry is left for Kaleb or Alfred to decide.

Exit: the ported T11 passes the reconcile doc's pass/fail tests on a signed 0.10.8+ build, the T84 save suite stays green, and a new T11 approval record is written against the HavenlineLevel1 source.
