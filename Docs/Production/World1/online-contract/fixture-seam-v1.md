# World 1 · Lane C fixture seam v1

**Fixture only.** No runtime registration, HTTP transport, authentication, JSON-RPC client, SQL, privileged endpoint, receipt grant, deletion, billing or device report. Ordinary gameplay and the original save implementation are untouched. A owns composition and save-version dispatch; Forge owns authenticated server decisions; Warden owns independent acceptance.

The two Godot helpers are unmounted. Shape checks do not grant permission to dispatch. The save model uses synthetic checkpoints, per-session epochs and a deterministic command digest, never actual player saves or account data. The mock cannot demonstrate authenticated admission: Boolean inputs model verified facts for the test harness only. No callback in these files performs a network operation or makes a release build ready.

| Public client RPC | Permitted caller payload |
|---|---|
| `public.ensure_player_profile()` | Empty |
| `public.read_cloud_save()` | Empty |
| `public.write_cloud_save(...)` | Exact request UUID, expected revision, schema version, sim tick, device UUID, payload; fixture schema 18 only |
| `public.server_now()` | Empty; request is always uncached |
| `public.delete_my_havenline_account(...)` | Exact `p_confirm: true` only; no target principal |
| `public.health_check()` | Empty; six-hour cooldown is server-owned; never poll |

### Save flow modeled here

1. Open a new epoch after sign-in or switch. Confirm the profile, modeled Integrity result, and checkpoint before accepting new writes. Ignore stale callbacks. Sign-out removes this model's accepted and pending data.
2. Require the last accepted revision. Snapshot the input and bind its canonical fixture digest and request UUID before marking a save in flight. A reused UUID cannot stage different bytes in the same fixture epoch.
3. On ambiguous delivery, preserve the last accepted save and block new writes. A read must provide explicit evidence for the same pending digest and the expected accepted checkpoint; a higher revision alone is not the receipt.
4. An explicit rate limit, stale revision, or hold is not an accepted write. Holds do not clear by pausing or normal reentry. Only an actual server response can admit recovery in production. The local fixture has no authoritative restart, rate limit duration, replay retention or hold override.
5. The retained mock time never decreases in an epoch. Device wall-clock input does not exist in this seam. A server-side high-water mark and common claim/reward decision time are still necessary.

The released save schema, v17/v18 migrations, verified provider/Integrity request binding, durable idempotency and crash recovery, bounded offline interval claims, signed profile separation, backend clock, per-function and new guest limits, and server plausibility decisions remain open. A must approve registration and test discovery. No production grant or game authority can be inferred from these fixtures.

### Test evidence

Godot 4.7.2, isolated temporary project and XDG locations, no package/export:
- `test_rpc_fixture_fence.gd`: 46/46.
- `test_save_fixture_session.gd`: 40/40.

Input design archive digest: `03d406c882b0b3e0f78bfcc4e72813b92a1d6bedf383d36bd9cae90fb98bc7ed`. The separate bundled validator verified 105 hashes and all Run 0–10 sections. No design data is copied into this draft. No ordinary full CI, Android, live API, Play Integrity, SQL, billing, or independent visual acceptance executed.

Follow-on proofs are reproducible with `python tools/havenline/w1online/run_fixtures.py`. The runner copies only listed fixture sources into a temporary Godot project, checks the engine version and expected evidence, and does not use or activate the full game shell. The wallet/tender mock passes 37 assertions: earned cap independent of spending, normal free-first debit, same receipt identity across tenders, no mixed/partial switch, and distinct level counts. First Hearth is **off** outside the mock; its approved test package is 16 paid-origin Gems, three 30-minute tokens after Level 5, once; 47 minutes becomes 17. Token and Gem skips never stack or affect a gate, raid, purchase receipt, or loot. Store billing, offer activation, ownership, accounting durability, pricing, and the final $0 campaign proof are not established.

Optional exact-pack test: `python tools/havenline/w1online/run_fixtures.py --calendar-fixture /path/to/verified/data-pack/calendar_30day.csv`. The runner rejects the wrong hash and copies the pinned CSV only into the temporary test project, not the repository or runtime pack. At the time of that follow-on it added 65 assertions (211 total) for exact fixed Calendar preview/receipt parity, daily ordering, no missed-day catch-up, immutable replay, ledger cap, and staged dependencies. Day 30 appears only as a held rehearsal candidate; no vehicle unlock, use, or cash/stock is granted. The assumed UTC calendar day still requires shared authoritative server time and corresponding production claims. Without the exact input, the runner clearly reports Calendar NOT RUN.

### Elapsed-time follow-up

One canonical-player fixture now admits a server sample only when verified, uncached, inside the valid integer range, and no earlier than the high-water sample. Re-authentication invalidates fresh decision authority without allowing the same player's time to roll back. Calendar and reward decisions would read that same admitted timestamp; this fixture does not yet connect them or a real clock. The checkpoint anchor is assumed to come from an accepted server save, and the level and vault proof from trusted progression. New intervals require verified re-entry, exact anchor, and a positive elapsed duration. An accepted interval writes one immutable rehearsal receipt and closes the full measured interval so any capped tail cannot be resubmitted.

Study cases assert L10 held, L11+ capped at 8 hours, L20 and a partial L21 vault still capped at 8, final scoped L21 `storehouse_upgrade` verified before departure capped at 12, and a later vault receipt cannot retroactively raise a prior wait. Non-string vault IDs fall back to 8 hours without a script error, rather than unlocking 12 hours. “Before departure” is a conservative fixture guard, not a deployed entitlement. No production output, balance, client wall-clock, hard timeout thresholds, runtime wiring or server persistence is exercised. The follow-up adds **41** offline cases; with the exact Calendar CSV, the isolated runner at that point expected **252**. Forge still owns durable atomic interval receipts, time proof/source and cap application; Compass/Warden own policy and acceptance.

### Deletion marker boot follow-up

The mock boot result now distinguishes confirmed absence from an unreadable
or empty existing marker. Only confirmed absence with no marker bytes can
return to normal first boot. Absent or ambiguous evidence does not prove a
previous account was deleted. A completion marker is recognized only if it
was actually found, not from stale bytes after an unknown read result.
Conflicts remain held. This adds six cases (29 deletion and 258 total with
the pinned Calendar CSV). Witness values are fixture inputs only; no disk
read, cleanup, account creation, server call or deletion is implemented.

The elapsed-time boundary suite now checks one second below, at, and above
both caps, and immutable same-account replay after reauthentication. It retains
the exact earlier award even if later vault proof is present; an old epoch
cannot read it and the capped tail does not become a new interval. The runner
requires **56** elapsed-time assertions (**273** total with the pinned Calendar
CSV). These are isolated Godot fixture results, not backend acceptance.
