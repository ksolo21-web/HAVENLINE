# Harvest, danger and delivery feedback

[Gameplay revision 2c62cb2e](https://github.com/ksolo21-web/HAVENLINE/commit/2c62cb2e6f700ed9846fa7f3a95ba73a3e8408eb) changes when pickup, attack and storage messages appear. The controls and resource ledger retain their established behavior. All 979 gameplay files matched the GitHub project tree.

| Moment | What appears in gameplay |
| --- | --- |
| A living wolf begins an attack against the player | The threat rail reads “Wolf attacking”. [Native frame](fold-left/01b-Active-attack.jpg) |
| Gathered cargo lands on the character | The hero panel briefly shows the amount and type just received. The inventory rail still shows the total. [First pickup](fold-left/02a-Landed-pickup.jpg) |
| The player can keep gathering or return with cargo | The optional hint uses the existing objective header. The fallen wolf, axe and joystick remain visible. [Left-hand controls](fold-left/02b-Choice-at-real-contact.jpg) · [Right-hand controls](fold-right/02b-Choice-at-real-contact.jpg) |
| Cargo is still crossing to a shelf | The storehouse reports “Unloading”. [Transfer in progress](fold-left/06b-Shelves-filling.jpg) |
| The final eligible packet lands | The confirmation reads “Delivered” with the accepted trip quantities. [Settled shelves](fold-left/06c-Shelves-delivered.jpg) |

The southern route passed 48 checks and delivered 270 wood and 60 stone. The separate eastern route passed 42 and delivered 60 stone, 80 metal ore and one fuel. Both began with an empty pack at a previously purchased camp. Counts in the receipts reflect gameplay quantities. [Southern tick-by-tick feedback](south/Timed-feedback.json) · [Eastern feedback](east/Timed-feedback.json)

Both mirrored Fold runs passed 48 checks. They used Godot's desktop renderer with a simulated 1968×2184 viewport at enlarged text size and 2× gameplay zoom. The right-hand replay also recorded native input dispatch. The focused scene tested both gates, interrupted unloading and a missing shelf anchor. [Component checks](component/QA.log) · [Actual touch and drag input](fold-right/Native-inputs.json) · [Source binding](Github-binding.json)
