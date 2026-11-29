# T11 adapter boundary: existing Level 1 plot payments are not T10 receipts

**11/11 native inventory checks passed in Godot 4.7.2 headless.** Pinned prospective source:
`ae0e4448426cdce04f08c7f90f8f4c0c0cd42c44`; active tree
`31263294a08d1157224e60277017dc635dfa943c`. This probe used seven Git-verified native scripts,
**including unmodified inventory without the synthetic QA receipt overlay**. It only used
fresh in-memory books and snapshot/restore, not a game save, visible route, or integrated T10 recipe.

## Verified boundary

- Both historical transformation recipe IDs for shelter foundation and reinforcement fail as
  unknown offers in the active runtime. Attempted payment leaves the original ledger untouched.
  Appending an offer keyed by the historical foundation recipe ID to a copy of the actual native
  offers also fails staged configuration. The validation-only copy reuses an existing bill
  only to test its shape; it does not assign a T11 price or configure the game.
- An ordinary existing hearth offer accepts partial carried payments, and the exact
  partial state round-trips through the native inventory snapshot. Paying the remaining amount
  completes the offer once. A further payment is refused without changing the ledger.
  In the source, `FieldCarry.contribute` prefers HAND, then STOCK when unlocked, and commits
  the typed payment when a flight lands. The ordinary plot remains valid for its own design;
  it cannot be substituted for the historical T10 stored-only transaction contract.
- At spawn, stored wood is not open; attempting an ordinary stored-only payment at that point
  cannot work. Native raw wood is accounted as bundles; one wood bundle displays as ten units.
  Fuel is an explicit exception at one display unit per native unit. No exchange rate can be
  assumed for a future approved recipe from its UI text.
- Historical T10 expects a committed receipt with an exact recipe, stable target/revision and
  durable replay protection against **delivered** stock. No test here asserts those properties are
  already wired in `HavenlineLevel1`.

## Integration implication

Keep ordinary carried-funded construction paths intact. Bind approved T11 content explicitly to
an accepted T10 transaction on one native ledger; show committed/remaining quantities using
the approved units. An approved authoritative recipe must be reachable after the appropriate
warehouse entitlement and use actual available warehouse stock at final confirmation.
Test partial preview, last paid transition, one-short refusal, and retry after restart without
charging carried stock twice or exposing an unpaid shelter. Any alternate paid-before-storage
route needs an explicit design decision, not a silent fallback. Global save-shape decisions stay
with the existing save owner.

## Reproduce

In an empty disposable Godot project, copy the seven exact files listed in
`Native-authority-source-blobs.txt` from the pinned Level 1 source. Verify each Git blob,
copy `native_authority_probe.gd`, create a minimal `project.godot` containing
`config_version=5`, then run `godot4 --headless --path DISPOSABLE --script res://native_authority_probe.gd`
with isolated XDG directories. The separate prospective replay remains synthetic even
though it exercised full movement, warehouse, feeder and journal behavior.
