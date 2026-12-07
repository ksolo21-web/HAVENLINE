# World 1 account gateway

This change adds a dormant Edge endpoint and two additive migrations. The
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
metadata. Only the existing `gems` asset has a known ledger mapping. The
other asset mappings are null and prevent confirmation for their level.
All seeded offers and levels are inactive.

The Edge flag `HAVENLINE_W1_ACCOUNT_GATEWAY` and database
`w1_gateway_config.enabled` are independent and default off. The database
store mode defaults to `test`. Enabling the gateway requires Kaleb's separate
approval, verified deployed schema and source receipts,
canonical asset mapping and role checks. The live instance was not used for
this implementation or its tests.

The following owner-controlled adapters must be mapped to Forge's canonical
implementation before the gateway can serve a request. Their checked-in
fixture definitions illustrate the interface and have no deployment role.

| Adapter in `havenline_internal` | Contract |
| --- | --- |
| `w1_authority_progress(uuid)` | Returns canonical `level integer` and `revision bigint` for this account. |
| `w1_authority_plot_open(uuid,text)` | Reads authoritative eligibility, including an existing equivalent resource payment. |
| `w1_authority_verify_exit(uuid,integer,bigint,text,jsonb)` | Validates the exact account, stored verified proof, revision and pinned exit requirements. A client-computed hash is a lookup reference, not proof. |
| `w1_authority_non_plot_gem_receipt_count(uuid,integer)` | Counts distinct committed Class B Gem receipts for non-plot purchases such as axes and exits for this user and level. Count only successful ledger spends. All equivalent payment writers lock the same player row. |
| `w1_authority_apply_delta(uuid,uuid,text,text,text,integer)` | Delegates to the existing verified asset ledger path. Arguments are user, request UUID, asset, reason, source reference and signed units. |
| `w1_authority_admit(uuid,integer,text)` | Delegates to the canonical one-time progression writer in the same transaction. |

The existing postgres-only definitions of `apply_verified_asset_delta`,
`complete_verified_w1_level` and `store_purchase_free_test` are required
before wiring these adapters. Preserve their existing public ACLs and
transactional behavior. Completion verifies and credits without advancing.
Only the admission adapter can advance canonical progression. The game's
local journal projects the admitted level after its save publication. Forge
must establish the mapping between the local witness revision and the server's
verified progression revision. Neither the client stand-in nor a client-written
cloud save constitutes verification. The close of World 1 at L50 has a
completion receipt, with no L51 admission on this gateway.

This PR does not contain the original 13 migration files. Import their exact
version history from the build engineer's canonical snapshots before any
promotion. The seed script's `--check` verifies the checked-in source
snapshot. After any migration is applied, future catalog changes belong in
a new migration.

## Disposable tests

The CI job runs Deno request tests with fake principals and no network
permission. In disposable PostgreSQL 17 databases it exercises RPC signatures
and permissions, price and expiry, receipts, rollback, one-owner purchase
contention, server-side verification, reward mappings and one-time admission.
These are contract tests. The live ledger and verified progression adapters,
data import and native session transport require separate integration
verification.
