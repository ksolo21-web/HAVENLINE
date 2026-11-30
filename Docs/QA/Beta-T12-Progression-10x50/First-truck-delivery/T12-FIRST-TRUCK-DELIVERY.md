# T12 | First earned mixed-cargo truck delivery

**12 checks passed.** The same [earned truck and garage](../First-garage-truck/T12-FIRST-GARAGE-AND-TRUCK.md), unmodified native Level 1 source `cec9ec89096b4e2bfb7494456f6b4a0c06da8980`, was loaded from a disposable copy. The character walked to the truck from the purchase plot, pressed its native touch Drive button, and drove out. A genuine pine and the starter quarry supplied wood and stone through the game’s normal blade and pickup functions. The harness did not issue goods, create drops, move the actor/vehicle directly, disable enemies, or invoke an inventory unload.

At the field stop, the truck held 7 wood and 6 stone bundles. Stopping outside camp did not credit the warehouse. The return picked up additional native cargo, so conservation is measured from the actual final manifest at the docking boundary, not from the earlier field stop.

| Bundle | Warehouse before parking | Aboard at docking | Warehouse after one unload |
| --- | ---: | ---: | ---: |
| Wood | 2 | 13 | 15 |
| Stone | 0 | 9 | 9 |
| Meat | 23 | 2 | 25 |

After native parking the cargo bay emptied and exactly one unload event fired. Waiting in the bay did not pay again. A separate process restored the parked truck, empty cargo bay and exact warehouse quantities; save SHA-256 matched `30ead88d37498637e2131cfda37a5ea391a21d9ca47af983da7f217700004496`.

To reproduce, set `T12_LEVEL1_PROJECT` to the exact project and `T12_PAID_FIXTURE` to the previously earned truck save (SHA-256 `f1fd30fc87cc05283562110078d3d892171bd097c01f7429d63de9b9f5571770`); run the adjacent `delivery.sh` with Bash. This validates a normal native bulk transfer. It does not validate an interrupted unload, refueling, or a specific World 1 unlock slot. No live changes.
