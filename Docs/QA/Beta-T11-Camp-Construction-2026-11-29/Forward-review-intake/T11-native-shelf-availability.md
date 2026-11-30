# T11 protected binding: available is not the raw warehouse balance

The framework contract requires delivered **and available** stock. The prospective
Level 1 runtime pins these separately: `inventory.stored` holds authoritative typed
counts, and [native carry availability](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/field_carry.gd#L335-L346)
subtracts reserved outgoing packets while excluding not-yet-landed incoming stock.
It does not check storage entitlement itself, so a prospective T10 adapter must check
the typed entitlement separately. An ordinary plot can pull from carried goods;
that is not permission to use its path for a stored-only shelter transaction.

## Minimum integration change request

- A pure preview should read the current typed entitlement and available shelf
  quantity, not the raw stock count, actor pack, a warehouse label, or an incoming
  packet. Empty entitlement is not unlocked by a funded pack. Pending incoming
  stays ineligible until the journal accepts its landing.
- At first commit, validate the exact T10 internal intent key and revision then
  recheck availability in the same publish cycle that stages the exact native debit
  and receipt. Do not insert an await or let worker/conveyor transitions interleave
  after this check. An exact latest replay returns its receipt before price/balance
  revalidation and cannot debit again. Stale or conflicting intents remain denied.
- The native journal is still the sole debit/publication owner; don't subtract from
  simulated availability without committing the authoritative ledger, persist a second
  ledger, or cancel another job to make the shelter affordable. No production bill,
  recipe, target identity, save version, or priority change is proposed here.
- An existing outgoing player packet may alter available stock without changing
  `stored` until it lands. Current [raw conveyor launch](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/field_conveyors.gd#L158-L172)
  and [worker repair load](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/field_survivor.gd#L374-L397)
  check availability and immediately move balances. Do not subtract a worker or
  conveyor packet twice once warehouse stock has already been debited.

## New exact-source check

10/10 assertions, Godot 4.7.2 headless on prospective Level 1
`cec9ec89096b4e2bfb7494456f6b4a0c06da8980`, unmodified and distinct from the
T11 synthetic receipt overlay. The probe instantiates the real native inventory and
carry component. It uses ordinary in-memory test purchases/deposits and explicitly
constructs reservation records to test the read contract; it does not claim a real
shelter payment, live flight replay, persistence, rendered image, allocation priority
or execution race. Two landed wood with one outgoing reservation become one
spendable wood, not two or three. Cancelling makes availability two without changing
the ledger; actual inbound landing can make three. Stone remains independently typed.

When integration becomes eligible, extend the existing normal-input delivered-shelf
witness with these named contention cases: funded preview → ordinary outgoing
reservation → T10 refusal/no mutation → cancel/real arrival → one successful
T10 debit/reveal → exact retry and cold restart. Also test native logistics
winning and losing the last available unit, with no rollback of a previously paid job.
Integration and T14 journal compatibility remain review boundaries.

To reproduce, import the pinned native project and run
`godot --headless --path HavenlineLevel1 --script /absolute/path/t11_shelf_availability_probe.gd`
with disposable XDG directories. No user save is loaded or written.
