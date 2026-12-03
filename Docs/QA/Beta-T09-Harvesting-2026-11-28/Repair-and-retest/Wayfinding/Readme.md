# Camp arrival and the two Pack choices

Commit `43bb3ba45977c79d8ef5c45f04ae8574529125ba`, scene `res://field_opening.tscn`. All six altered source and test files are listed in [Source.sha256](Source.sha256). Each native route began on an isolated copy of the previously earned paid-camp save. The lead gathered, carried and delivered its supplies through normal inputs. The southern test placed one live alpha during setup.

| Evidence | What happened |
|---|---|
| [Left-hand Fold](fold-left-stick/Visual-checks.json) and [right-hand Fold](fold-right-stick/Visual-checks.json) | At 1968×2184 with large UI and actual 2× pinch, the lead opened Pack in the field, continued harvesting at the quarry, then returned through the south gate and unloaded. Each 37-check run verified controls, contact geometry and the counted shelf receipt. |
| [Phone](phone-east-stick/Visual-checks.json) | At 1080×2400, standard UI and 1×, the lead read Pack, returned directly through the east gate with ore and fuel, then unloaded. |
| [Small phone](narrow-phone-complete/Visual-checks.json) | At 360×640 and 2× with large UI, all 37 route checks passed. The production camera shows the live hit, both Pack choices, the gate and deposited supplies. Three earlier views from a memory-limited rehearsal are retained separately in narrow-phone-stick. |
| [Four native gate crossings](native-four-crossings/Gate-transitions.json) | In a separate paid test fixture, ordinary touch movement crossed each gate both ways. On the first inside simulation tick, orbit axes parked and IN CAMP appeared. On exit, the axes resumed immediately. Each of the four original JPEGs in that folder shows the actual crossing tick. |

The full option reads “Gather more or return to the storehouse.” The field caption reads “Gather more or store cargo.” Controls and routes stay available throughout the caption. Its accessibility description retains the full choice. “IN CAMP” appears for 2.4 game seconds on inward movement through the earned perimeter. The warning rail continues to report actual threats.

The native sparse photos use Godot's desktop renderer and phone-shaped software viewports. Hardware device frame rate and a physical handset screen reader were outside this run. The JSON records the actual camera and HUD, changed inventory, screen-reader strings and live control geometry. The two continuous 1280×720 films additionally preserve the same-run stereo game mix and original frame packets.
