# T11 starter shelter: isolated Level 1 placement rehearsal

[Test receipt](Shelter-placement-receipt.json) · [Exact candidate asset and independent roof review](../../Design/CampShelter/2026-11-29/Starter-detail-candidate.md)

The asset was instantiated inside the actual Level 1 opening scene in a marked, disposable profile. The production scene, prices, unlock order, effects and storage schema did not change. This rehearsal exercised a closed shell with an approach waypoint, not an operable doorway. Dimensions (2.8 m high, 2.98 × 3.03 m maximum ground envelope), yaw and sites are provisional.

| Camp fixture | Half-metre sampled locations | Sites that passed geometry and approach routing |
|---|---:|---:|
| Furnace only | 357 | 0 |
| First expansion | 594 | 1 |
| Second expansion | 1,189 | 20 |
| All existing offers, eight paid conveyor routes | 1,189 | 15 |

The 2.5 m geometry sensitivity did not add early sites in either of the first two fixtures. The first-expansion site did not survive the full paid layout. Two positions passed both the second-expansion and full paid fixtures, at XZ (-3.5, 2.5) and (-4.0, 2.5). The former also grounded the exact GLB at Y=0 and left the existing ledger and saved layout unchanged. Recommend second expansion as the candidate to take to gameplay, not as an approved live unlock.

The late fixture used the native conveyor public grid, eight mounted routes and six resolved service endpoints plus inside the two gates. The shelter exclusion and new front approach were evaluated on a copied path grid. This is geometric path existence, not a walk-through, animation, sliding collider, or gate opening test. Fixtures grant existing purchases for layout testing; no new purchase was tested.

From a fixed inside-camp approach, project actual mesh vertices through the game camera. At 1× and 1.6× the shell fit both Fold7-shaped logical canvases; the 2× outer view also fit. The 2× inner view clipped the upper projection, even with a QA-only test of shelter-focused composition. Existing camera and global zoom stayed unchanged. Headless projection cannot certify visible HUD occlusion, playability, rendered quality, thermal behavior, or physical device performance. The focused assertions passed 23/23; inner 2× is separately flagged open in the receipt, not waived.

Next: resolve full-size inner 2× composition and record normal/zoom gameplay footage for independent visual review. Before purchase or tier binding, approve live rules and build readily testable door/threshold and repair behavior and run production layout and replay checks.

Reproduce from the checkout; use a disposable profile and pass the exact binary if it is outside the default checkout path:

```bash
profile=$(mktemp -d /tmp/havenline-l1-v3-shelter-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
godot --headless --fixed-fps 60 --path HavenlineLevel1 \
  --script res://tests/qa_t11_shelter_placement.gd -- \
  "--l1-disposable-profile=$profile"
```
