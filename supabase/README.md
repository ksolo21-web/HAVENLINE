# World 1 account deletion retention

Migration `20261206201406_w1_anonymized_retention_hour_round.sql` mirrors the migration applied on 2026-12-06. Its complete deletion function is the committed snapshot of `public.delete_my_havenline_account(boolean)`. Forge previously applied `20261205142811 w1_delete_account_anonymize_ledger` outside this repository. The repository contains no copy of that earlier migration.

## Retention clock

Deletion copies non-identifying purchase and economy fields into the two audit tables. New copies and existing audit rows use the original decision time rounded down to the UTC hour. At 07:00 UTC daily (02:00 Eastern in winter), pg_cron runs `havenline_internal.prune_anonymized_records()`. One call removes every row whose stored timestamp is strictly older than 365 days. There is no leap-day adjustment.

For example, a decision at 10:37 UTC is stored as 10:00 UTC. Its cutoff arrives 37 minutes earlier than 365 days after the original decision. Across an hour, rounding can advance eligibility by just under 60 minutes. A row exactly at the cutoff survives that run. Actual removal occurs on the next scheduled run after eligibility, so a row can remain for up to another day on an active project. A paused Free project must wake before scheduled jobs can run again.

Privacy-policy wording should explain what survives account deletion: “After you delete your account, we keep only non-identifying purchase and economy records with timestamps rounded to the hour. We remove them in a daily cleanup once the recorded transaction is more than one year (365 days) old.” Account deletion does not start a new one-year clock. Older transactions can qualify for removal on the first cleanup after deletion.

## Local verification

Run `psql -X -v ON_ERROR_STOP=1 -f supabase/tests/retention.sql` as the owner of a disposable PostgreSQL 17 database with pg_cron preloaded, its database set to the test database, UTC cron scheduling and active job launching disabled. The suite creates minimal stand-ins, applies the mirrored migration twice, exercises the real deletion and prune functions using client roles, and rolls back. The real hosted database is unnecessary for this test.
