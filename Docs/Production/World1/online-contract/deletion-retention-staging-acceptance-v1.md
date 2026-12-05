# World 1 Lane C · Staging acceptance for receipt expiry and self-deletion

**Evidence plan only. No tests here were run against a backend.** Baseline: Lane C `740db78b`, tree `f791fdc9e45c5e3f31b1ad2453eb3057587f9e04`. Contract: [Account removal and retention](account-deletion-retention-v1.md). The deletion state fixture already covers same-principal scope, ambiguity after restart, no automatic resend, no premature local purge, and completion markers. The cases below cover server behavior that fixture cannot witness.

## Before staging

Forge supplies an isolated staging schema, synthetic accounts A and B, the authoritative time fixture, sanitized evidence, and a rollback/reset plan. A function/schema reviewer verifies caller and search-path rules, privileges, locking order, and `players.user_id ON DELETE RESTRICT`. Privacy review confirms exact audit projection, retention and backup disclosures. Seven days for full ordinary receipts is **proposed**; pin the approved duration and exact inclusion boundary before running expiry tests. Treat clock, queue state, retry marker lifetime, and deployment revision as recorded inputs; do not guess them from client state.

## A. Ordinary expiry: no account deletion

| Case | Staging scenario | Required evidence |
|---|---|---|
| E01 | Seed A/B payload-bearing receipts immediately before, at and after the pinned cutoff; run only the receipt cleaner twice. | Matches the approved boundary and rerun is a no-op. A/B accounts, profiles, current saves, entitlement balances and audit rows are unchanged. |
| E02 | Reconcile the same accepted request before full-receipt expiry and after expiry while its minimal retry marker remains valid. | Both outcomes refer to the original decision under the approved retry response; no new revision, resource delta, grant, or live receipt. A changed payload is not equivalent. The marker contains no save payload or credential. |
| E03 | Retry after the full receipt and marker are both absent; use separately (a) stale expected revision, and (b) a fixture with otherwise matching revision but no original-admissibility evidence. | Both fail closed; a revision match alone does not make an old request fresh. Current checkpoint unchanged. Legitimately fresh request under the same account still works under the agreed policy. |
| E04 | At the cutoff, overlap a cleanup pass with reconciliation of an already accepted request; exercise both commit orders and a cleanup interruption/restart. | No double acceptance, lost current save, or window where a pruned request is accepted as new. Full receipt/marker relationship and retry decision remain valid under either ordering. |

## B. Explicit, signed-in self-deletion: remove the account

| Case | Staging scenario | Required evidence |
|---|---|---|
| D01 | A confirms removal with unexpired receipts and a retry marker present; B has its own representative rows. | A's receipts/markers → saves → player (profiles cascade) → auth user are removed in the specified order. The FK is unchanged, B remains unchanged, and no A-identifying marker, token, or identifier is retained in the anonymous projection. |
| D02 | Inject a staging failure after the audit projection and after each ordered deletion boundary, including just before commit; then perform a deliberate new attempt only after trusted evidence that the first did not commit. | Every failed transaction rolls back both audit and removals; original data remains intact; no success/purge witness leaks. One successful commit yields only the approved audit projection, exactly once. |
| D03 | Race an authenticated save/retry with deletion, for both commit orders, then try a stale session and a distinct new guest fixture. | No resurrection of an A receipt/save/player after the deletion commit. Stale A cannot write under B or the guest; no old entitlement, hold or data is inherited. |
| D04 | Lose the success response after commit, then exercise the approved read-only reconciliation path. Repeat with missing or wrong-scope proof. | Only independently trusted original-scope completion permits local purge. Missing profile/auth or a different user's session is insufficient. No automatic retry, purge, or guest creation on ambiguity. If no supported mechanism survives auth removal, keep this case HOLD. |
| D05 | Exercise the separately approved anonymous audit expiration, including a one-year boundary fixture. | Anonymous projection uses only approved non-identifying facts and expires on its own policy, without recreating account links or using ordinary receipt cleanup. No claim about backups until inventory and retention are proved. |

A missing trust mechanism, a partially applied deletion, or uncertain receipt replay leaves the associated gate **HOLD**, not PASS. Staging evidence should record case ID, package and schema version, fixture clock/cutoff policy, outcome, before/after row counts and checkpoint revisions, and redacted witness digests. Keep actual IDs, payloads, auth credentials, raw receipts, and fixture-to-user mappings out of shared evidence. Forge executes; independent Warden and privacy review the evidence. No live cleanup, retention change, or deletion is authorized by this sheet.
