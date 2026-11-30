# T12 | Separate a working truck from a working fuel loop

The current native Level 1 truck does not prove the proposed World 1 fuel economy. In exact `cec9ec89096b4e2bfb7494456f6b4a0c06da8980`, the registered vehicle journal contains health, position, purchased/cargo/wreck data, but no tank field. The current on-foot salvage system has its own typed fuel cans and donor; loose fuel in the player's pack, warehouse, or truck cargo is not an engine balance.

**Runtime witness:** In a disposable v14 QA profile with garage and truck already paid (not a fresh paid-drive-through), stood within the working boarding range, used the native Drive keyboard input, and sent normal touch-steering events. The truck left the garage/camp, moving from Z 2.68 to 8.638, with zero loose fuel in all three ledgers. The player left using the native control; a new process restored the outside vehicle at the recorded point, with the same save digest and still no tank. The harness staged the boarding approach, not the driving position. A preliminary position in front of the other side of the garage did not expose the boarding control; the test now samples a legitimate free approach.

## Progression consequence

- The existing first-drive/transport condition and the proposed sustained-fuel condition require separate evidence. This native build supports the first; its ability to drive with no fuel does not support the second.
- Treat T18/T32's first tank and refinery plan as downstream work. Before a world-level task requires fuel-dependent driving, verify a funded first tank credited once, actual vehicle-level drain/refill, and a reachable on-foot fallback from an empty or stranded truck. Verify that the player can choose a fallback without the vehicle or an already-built refinery.
- Do not double-count a can as both loose stock and tank fuel. Test whether salvage and refined fuel feed the same typed transfer, with one debit. Preserve older owned and parked vehicles until an explicit compatibility policy for their starting tank is chosen. Do not infer the per-can tank conversion from the can's inventory count.
- Current implementation was not changed, no tank was invented, and no level gate is activated by this audit. The stable-id campaign sequence can reserve this witness requirement without deciding the actual level.

Replay with the pinned project and copied synthetic QA fixture (SHA `dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e`). Set `T12_LEVEL1_PROJECT` and `T12_PAID_FIXTURE`, then run `bash run.sh`. It creates a separate save and isolated log paths.
