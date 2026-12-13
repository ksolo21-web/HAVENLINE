# World 1 account gateway

This change adds a dormant Edge endpoint and three additive migrations. The
existing account migrations were kept outside this repository by Forge. These
migrations depend on the existing `public.players(user_id)`,
`public.owned_asset_catalog(asset_key)`, and `havenline_internal` schema. The
disposable tests provide only the relevant prerequisites and a contract
fixture for the existing authority.

## Request boundary

The native client can send a bearer session token to
`POST /functions/v1/w1-account-gateway` with one of these action envelopes.

| Action | Additional fields after `action` and `account_id` |
| --- | --- |
| `quote_plot_gems` | `offer_id` |
| `confirm_plot_gems` | `offer_id`, `quote_id`, `gems`, `idempotency_key` |
| `confirm_level_complete` | `level`, `exit_receipt_hash`, `client_revision`, `idempotency_key` |
| `admit_next_level` | `level`, `exit_receipt_hash`, `client_revision`, `idempotency_key` |

The Edge process verifies the session with Supabase Auth, checks the supplied
account against the verified UUID and forwards only allowlisted fields. Only
the server's `service_role` credential can invoke these four public-schema
functions. Ordinary authenticated and anonymous sessions have no execute
permission. Internal tables have RLS enabled and no grants for those roles or
the gateway role. The database functions derive price, balance changes,
entitlement, progress and seen classes from server records. A malformed
request returns a rejection. An unavailable authority holds rather than
returning a success.

A price quote is pinned to its owner and offer for ten minutes. An already
committed purchase can return the original quote and receipt after expiry,
with no second debit. A plot debit uses the existing `gems` asset and
`store_spend` reason. Completion credits use `level_reward`. Each mutating
call uses the existing player-row lock and one transaction. Per-user plot,
level, reward and admission uniqueness are independently enforced. The exact
UUID for a ledger event is the first 128 bits of SHA-256 over the
domain-separated stable text key. The call envelope uses these text keys:

- `plot_gems:{user_id}:{offer_id}`
- `level_complete:{user_id}:{level}:{exit_receipt_hash}`
- `admit_next_level:{user_id}:{level}:{exit_receipt_hash}`

A reward ledger key appends `:{reward_key}` to the completion key before
UUID derivation. The Edge code never reads or returns the server credential
in a response. It uses environment-provided Supabase configuration.

## Source catalog and activation gate

The seed snapshots the checked-in reward design for all 50 levels. L01 uses
the pinned Data/levels F23 exit rule. L02–L10 use the playable LevelDefs with
their earned customer demand counts. L11–L50 retain the pinned draft exit
rules from Data/levels. The approved December 7 catalog contains 51 land and works offers, including two each at L8 and L9. Their first-checkout prices sum to 122 Gems. Each resource bill comes directly from its existing receipt. Quotes use missions typical-active minutes (4,929.7 in the published one-decimal rows, rounded to 4,930).
The server applies the 8× ratio floor to the base price and then escalates by 1.15 per prior same-level Class B Gem purchase, rounded half up. Either L8 or L9 plot costs 4 Gems as the first shortcut and 5 as the second. Confirmation checks the count again under the player lock, even when rounding would give the same price.

Reward display rows retain their reviewed order, quantity, label and
metadata. Migration `20261207120002_w1_verified_authority.sql` maps each reward to the owned asset catalog, sharing Gems and equal-duration tokens. It also seeds disabled canonical exit rules for catalog version `w1_camp_20261207`. Approval and minimum verified active seconds must come from the rule owner. The checkpoint producer must supply the exact required bill and state keys for that version.

The private adapters follow the December 7 schema snapshot. A player row lock serializes account writers. Completion checks the current cloud revision and checksum against trusted checkpoint evidence, versioned approved exit rules, active time, eligible orders, exact paid bills and prior completion. The client witness identifies a retry. The submitted revision must identify the verified server checkpoint. Trusted non-plot Class B writers record their canonical ledger request in `w1_nonplot_spends` inside their purchase transaction.

Debits and rewards call the postgres-only `apply_verified_asset_delta` and require its accepted status. Admission calls `complete_verified_w1_level`, the sole writer of canonical advancement. L50 calls that writer in the final reward transaction to close the world. The public service role can execute only the four gateway wrappers in this integration.

Both activation flags default off. Plot checkout also requires the canonical free-test store mode. Promotion, rule thresholds, real authenticated native transport and service-role enablement require separate review. The retention migration and cron job are outside this change.

## Disposable tests

The CI job runs Deno request tests with fake principals and no network
permission. In disposable PostgreSQL 17 databases it exercises RPC signatures
and permissions, price and expiry, receipts, rollback, one-owner purchase
contention, server-side verification, reward mappings and one-time admission.
These are contract tests. The live ledger and verified progression adapters,
data import and native session transport require separate integration
verification.

### Linked account inventory replicas and erasure

The optional W1 Edge gateway accepts three additional actions for a verified,
non-anonymous Google identity. The bearer subject must equal account_id.
The Auth service key stays on the server. The feature remains off in unconfigured builds.

* read_replica returns revision 0 if absent, otherwise a revision, checksum, schema_version and payload.
* write_replica accepts the last observed revision, an exact UTF-8 inventory snapshot
  string (version 18, up to 1 MiB) and its lowercase SHA-256. A 409 returns the
  winning revision and checksum. Re-read before resolving a conflict. Never retry
  with a new revision implicitly. This is untrusted backup data, separate from
  verified progression, receipts, purchases and the active world save.
* delete_account requires explicit confirmation equal to DELETE. The gateway checks
  the cleanup trigger before calling Auth Admin for a hard delete. Deleting the
  Auth row removes the replica by FK and clears W1 and player rows transactionally.
  A successful reply includes a correlation receipt, not an additional retained
  user record. The client signs out. Device-local play remains available.

Before a release, verify the complete upstream player FK graph, any Storage
object ownership, retention requirements and the public deletion request page
in staging. Disposable fixtures cannot certify production cleanup or store compliance.
