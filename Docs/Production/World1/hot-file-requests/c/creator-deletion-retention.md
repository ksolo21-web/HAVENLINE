# Creator grants: account deletion and retention acceptance

**Draft handoff to Forge and Lane A.** This is an integration hold on Creator signature grants, not a change to the account-deletion endpoint or the ordinary store rollout. No production data was read, written, or deleted.

## Verified source seam

At [draft PR #161, head `67ada63d`](https://github.com/ksolo21-web/HAVENLINE/pull/161), the [asset retention projection](https://github.com/ksolo21-web/HAVENLINE/blob/67ada63d84da24c17d144fd0ea02664ec561a542/supabase/migrations/20261206201406_w1_anonymized_retention_hour_round.sql#L65-L93) copies the exact asset key, reason, amount, direction and UTC hour. The asset input is scoped to the deleting caller, with no class exclusion in this copy. The store projection also retains the exact SKU and grant asset. [Current retention tests](https://github.com/ksolo21-web/HAVENLINE/blob/67ada63d84da24c17d144fd0ea02664ec561a542/supabase/tests/retention.sql#L64-L86) verify an ordinary Gem/store example, removal of direct identifiers, and restricted readers. Those tests do not demonstrate that an exact key restricted to one publicly recognizable owner is anonymous. No real Creator grant or retained Creator record was observed.

## Proposed default

- Keep signature cosmetics outside the ordinary store path, even for Game Master free claims. Do not admit signature grants until Forge establishes a server-owned grant class/identity and a deletion-aware storage path. Do not classify by a substring in a key or accept a client-supplied classification.
- Omit the exclusive grant from general anonymous retention. Renaming it to “Creator cosmetic,” hashing its key, or keeping its distinctive event/hour is not enough if the cohort is still one. If a separate identifiable security audit is necessary, document its purpose, access and deletion deadline explicitly; do not route it into the anonymous table. Leave ordinary approved Gem/store control rows and their 365-day retention intact.
- Account erasure clears game data and equipment. For a fresh signup with the same verified principal, do not restore prior account entitlements automatically. Preserve the two private Game Master slots and the distinct Creator designation; whether and how a newly created account binds to a slot after deliberate erasure remains an explicit policy decision. Apply any approved rebinding as a fresh server decision, not recovery of the old account. No resurrection of old grants, equipment, cloud saves or receipts; no Creator crossover to the second GM. Ordinary sign-in refresh is not deletion.

## Disposable test matrix before activation

| Case | Required evidence |
| --- | --- |
| Delete with an ordinary Gem/history row and a synthetic singleton-owned cosmetic | Authorized self-delete only; ordinary control retained with the approved fields and expiry; no exclusive key, reason, stable hash, equivalent exclusive row, or uniquely linked timestamp survives general retention. Check both retained tables and current profile surfaces. |
| No-purchase invariant | Signature equip/claim cannot generate a Play charge, normal store receipt, GM SKU claim, gift, or transfer. An invalid synthetic attempt must not move value or become a retained receipt. |
| Retry and failure | Preserve the order: cloud save receipts → cloud saves → players (profiles cascade) → auth user. Keep the auth foreign-key restriction. Verify rollback on induced failure and no duplicate retained ordinary row on a repeat request. Use only synthetic accounts in disposable PostgreSQL. |
| Fresh enrollment and second GM | Re-register synthetic primary verified principal and the synthetic second slot; exercise the approved role rule. Confirm unrelated account data stays intact, stale session and old receipts cannot authorize a claim, and former public equipment never returns. |
| Public profile and shared moments | App-controlled profiles and caches no longer serve the old equipment/title after verified deletion. Separately verify fresh projections and stale cache expiry. Do not promise recall of already-exported copies. |

**Ownership:** Forge chooses and proves server storage/retention and private binding rules. Lane C owns the contract and synthetic mock acceptance. Lane A verifies app-controlled deletion/cache presentation. Warden reviews the eventual exact candidate. This handoff does not apply SQL, select a live binding rule, change the owner’s Creator features, or claim a live privacy issue.
