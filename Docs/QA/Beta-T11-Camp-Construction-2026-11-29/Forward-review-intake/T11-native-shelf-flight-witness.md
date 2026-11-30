# T11: in-flight stock reservations on real native carry and journal

**12/12 checks passed** across two processes on exact prospective native
`cec9ec89096b4e2bfb7494456f6b4a0c06da8980` (979 tracked files, unchanged).
This follows the [component check](T11-native-shelf-availability.md) with actual
native packet objects rather than synthetic reservation dictionaries. Godot 4.7.2
headless, no engine warnings/errors. The separate test shim stages prior native
purchases and one raw bundle into a disposable profile, positions the actor, and
advances the actual Carry component. It does not claim an ordinary player input
route, physical hardware evidence, render, shelter payment, or full T10 adapter.

| Observed phase | Stored wood | Spendable wood | Queued into shelf | Reserved from shelf | Paid to ordinary upgrade |
|---|---:|---:|---:|---:|---:|
| New staged test bundle on the player | 0 | 0 | 0 | 0 | 0 |
| Native warehouse flight scheduled | 0 | 0 | 1 | 0 | 0 |
| Warehouse flight landed | 1 | 1 | 0 | 0 | 0 |
| Native ordinary upgrade flight scheduled | 1 | 0 | 0 | 1 | 0 |
| Flight cancelled | 1 | 1 | 0 | 0 | 0 |
| New ordinary upgrade flight landed | 0 | 0 | 0 | 0 | 1 |
| Separate cold process | 0 | 0 | 0 | 0 | 1 |

The ordinary purchase is a partial payment to the existing reinforced-storehouse
offer, not an invented T11 shelter bill. The native primary bytes were unchanged
across the cold read. This is why the protected binding must recheck free,
entitled shelf stock at the exact commit rather than trusting a previous preview
or the total drawn on the stock display. It must not cancel unrelated valid
reservations. Test the approved shelter adapter's denial and success against this
same physical sequence after a reviewed recipe and integration base exist.

Run `bash run-t11-native-shelf-packets.sh /path/to/imported/HavenlineLevel1`.
It creates one marked temporary profile, runs writer and reader, and preserves
their logs. The caller supplies a disposable exact project; no user save is read.
