# T12 World 1: repair five backward dependencies

[Revised proposed order](world1-proposed-sequence.psv). The old row IDs stay stable for review.
The new slot column is a suggestion, not an unlock schedule. No price, save, runtime, or task
approval changed. Positions 18–50 retain their tentative order and still need producer evidence.

| What the original draft put too early | Requirement verified in the prospective build | Revision |
|---|---|---|
| First stored wood | First expansion, then paid starter storehouse | Put delivery after both, not immediately after furnace. |
| East expansion | All three storehouse purchases, including advance | Pull the whole storehouse chain forward together. |
| Cooked meals | East expansion, then paid cooker | Put the first cooking cycle after the expansion. |
| First sale (two missing dependencies) | Counter needs the east expansion, and current orders need cooked meals | Put sale after paid cooker and actual output; do not assume a separate earlier producer. |

18 audited ordering edges include starter storehouse before worker delivery (not necessarily
before the rescue itself), cooker before saw/quarry, cooker plus advanced storage before supply
conveyors, and advanced storage plus east expansion before garage, then vehicle delivery. The
exact reviewed graph is in the executable check. All four new planning tests passed along with
eight existing topology tests. This is a source-order check, not a playthrough or proof that
every requirement across 50 positions has been found.

Sources on prospective `cec9ec89096b4e2bfb7494456f6b4a0c06da8980`:
[native build requirements](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/field_progression.gd#L13-L22);
[storage access/sequencing](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/field_inventory.gd#L223-L238);
[counter activation](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/field_settlement_loop.gd#L45-L55);
[meal-backed order](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/field_settlement_loop.gd#L257-L291);
[worker receipt evidence](https://github.com/ksolo21-web/HAVENLINE/blob/cec9ec89096b4e2bfb7494456f6b4a0c06da8980/HavenlineLevel1/field_settlement.gd#L205-L216).

## Do not turn assumptions into campaign rules

- Do not make a particular pet mandatory just because the old Continue preview validates an
  owl hit. Preserve owners’ earned saves while keeping new campaign requirements separate.
- A new truck may make the first trip before recurring fuel only if its purchase really funds
  the first tank once. A legacy empty truck needs a reachable on-foot fuel path by its first
  trip. Neither case is proved by this order. Decide and test before setting a truck-slot gate.
- Work through a fresh profile from hearth to first served meal; retain dated save/receipt
  evidence. Confirm actual raw-source reach, required storage type/available balances, a real
  cooked product, one sale, and cold restart. Later producer/price decisions and production
  campaign integration still depend on the designated system owners, including T10/T11/T14.
