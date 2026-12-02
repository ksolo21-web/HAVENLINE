# World 1 terminal contract guard

Pinned to PR #118 c6a9762c5a7735ae288234db6f108249043e7017 and T85 rev 6 dab2daa4f01222995bf5d2537ef71c0f877588e3. The published standalone verifier tests only that the L50 exit description is truthy and does not compare the world exit rule. The exact generator separately catches edited data. This patch makes the standalone verifier reject three contradictory terminal states as well: a repeatable milestone with camp reset, automatic unreleased-world travel and a placeholder object instead of the authored exit rule.

Verified on disposable copies: L1–10 verifier PASS; L11–50 verifier PASS (27/27); full mutation suite PASS (89/89); byte reproduction with generator PASS. The two level files and all other data files are untouched. The three before/after CLI results are recorded independently in witness.json. The patch is review material only, not applied to PR #118 or the engine.

To reproduce, copy the exact #118 checkout, apply terminal.patch to the candidate copy, and run `python3 witness.py /path/to/original /path/to/candidate`. Run both verifiers and the mutation suite from the candidate folder.

## Loader handoff: live checks still required

- Refuse completion after radio step 1, with 31/32 paid item IDs, with 21/22 eligible orders, or without W1-L49 completion. Verify no additional payment or completion marker on refusals.
- With all requirements present, submit twice, exercise a locked checkpoint then retry, and reopen in a fresh process. Record exactly one durable completion without another debit or a phantom success.
- Keep the paid camp and the existing customer/raid settings (10 raiders including 3 alphas, gates at 56 max HP). Allow ordinary camp gameplay after the milestone; do not advance to an unreleased World 2 or add post-L50 escalation.
- Native later-level loader, replay handling and real-device evidence remain unverified here.
