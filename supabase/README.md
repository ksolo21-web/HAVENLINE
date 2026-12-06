# World 1 deletion audit retention

Forge applied the existing World 1 schema outside this repository. Review this additive migration against a staging copy of that schema and execute it in one transaction during a quiet deletion window. The migration reads the installed deletion function and replaces only the two audit timestamp expressions. An unfamiliar projection aborts the migration for review. The original session checks, locks, random insertion order, typed projections, deletion order and existing authenticated grant are preserved.

New copies and both historical audit tables use the UTC hour containing the source decision. At 03:17 UTC daily, pg_cron invokes the internal prune as its scheduling owner. Each invocation deletes up to 500 of the oldest eligible rows across both tables. A row becomes eligible strictly after one UTC calendar year from its stored hour. A backlog larger than one batch can take multiple days to clear. A Supabase Free project paused after a week of inactivity runs no jobs until awake. Ordinary cloud-save receipt cleanup has its own policy and schedule.

## Local verification

Use a fresh disposable PostgreSQL database with pg_cron installed and preloaded, pointing at the test database and configured for UTC. Disable launching active jobs for the test. As its local owner, run:

    psql -X -v ON_ERROR_STOP=1 -f supabase/tests/retention.sql

The test constructs a minimal previous schema inside a transaction, exercises the actual migration, and verifies rollback removes its objects and schedule. Session and save functions in the fixture model the stated existing contracts. The expiration checks cover staging acceptance case D05.
