# World 1 · Account removal and retention (Forge handoff)

**Draft contract; no endpoint called, SQL applied, real account deleted, or Play policy acceptance claimed.** Administrative evidence and identity mapping stay out of public files and client builds. Never use a client or test identity as a trusted server result.

## In-app behavior

1. Offer deletion only in a signed-in account settings screen. Explain deletion, authenticator consequences, data copied into the limited audit history, and timing; request explicit confirmation in a deliberate second action.
2. Scope to the original verified account. Persist the pending marker before the self-only request. Do not include a target user or device principal in the RPC arguments. Freeze progress and automatic guest creation until resolved; do not create an account or automatically resend after uncertainty.
3. A failed network response, expiration, missing profile, different active account, or signed-out session does not prove deletion. Read-only reconciliation needs same-original-scope evidence. This draft does **not** introduce a seventh RPC or propose storing original identifiers in a completion marker. Forge must define a permitted trusted receipt/reconciliation mechanism that survives removal of the auth row; hold when it does not exist.
4. Only verified removal permits clearing the correct local account's tokens, app caches, saved state, and associated backups. If wipe or marker write fails, remain blocked rather than displaying false success. Store only an identity-free completion marker. Reopening the game cannot bring the removed account back or create a guest automatically. Starting another account deliberately uses normal onboarding, outside this fixture.
5. Google Play also needs a public deletion request entry. URL, owner, flow and policy review are pending; do not publish an invented URL.

## Server-side transaction (Forge only)

- Fresh/self verification, confirmed intent, no caller-supplied target, server-derived principal, least-privilege authenticated execute, explicit schema-qualified access, validated function security and atomicity are acceptance conditions. Rate limits, in-flight save fence and per-principal serialization must prevent concurrent mutation from re-creating data.
- Before deleting, create the required anonymized Gem-history and store-receipt audit projections in server-only custody. Use a random audit ID, approved non-identifying fact fields, hour-rounded timestamp, and one-year expiration. Do **not** copy the user/owner/device ID, request ID, source reference, receipt ID, before/after running balance, sign-in subject, contact detail, token or raw provider receipt. No lookup or back-reference can recreate an account shadow. Verify allowed projected fields, row count, randomness and lack of retained linkage; reconcile exact audit fields with Forge and privacy review before deployment.
- Delete in this order: `cloud_save_receipts` → `cloud_saves` → `players` (cascading `player_profiles`) → auth user. Preserve `players.user_id ON DELETE RESTRICT`. Confirm ancillary server tables, triggers and suspended claims cannot retain/reattach unapproved personal data; inventory backups separately before making retention promises.
- Audit projection and intended deletions must succeed or roll back together. A completion response is only possible on verified commit; no leaked audit/account identifiers. Keep failures safe and do not accidentally use a future guest's profile as a witness.

## Ordinary save receipts

Seven days for full ordinary save receipts is a **proposal**, separate from the one-year anonymized deletion audit. Define a bounded, server-only minimal retry marker and trusted request acceptance window so pruning old payload-bearing receipts cannot let their retries become fresh writes. If the marker is absent/expired and age/original admissibility cannot be proved, reject/hold; compare the authoritative expected revision and session as additional defenses, not a replacement for both rules. Do not preserve payload, credentials, or account-identifying deletion residue in anonymized audit. Forge owns batch pruning, access-control review, expiry timing, idempotency and operational monitoring; no automated cleanup was deployed here.

## Evidence and required checks

Godot 4.7.2 isolated deletion state fixture: 23/23. Verified locally: signed-in/self scope modeled, explicit confirmation, pending marker before dispatch, stale epoch denial, ambiguous read-only hold, no repeat dispatch/guest, no purge before original-scope proof, purge/account-switch separation, malformed marker and post-crash pending/final marker behavior.

**Still unverified:** end-to-end RPC trust/reconciliation, lock ordering and rollback on every server write failure, unchanged FK, audit projection and expiry, no account resurrection, receipt cleanup and timed replay, withheld local purge on incomplete result, Android settings UX, public deletion entry, update to privacy language, independent security/privacy review. Never use this mock as deletion or retention acceptance.
