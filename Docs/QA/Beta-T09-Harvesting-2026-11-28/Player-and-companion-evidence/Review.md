# T09 player harvesting and storage follow-up

The active beta runtime is 9a7846a01c47dc484ebfcebfc17f28ce4fe4a7ab. The independent forester C5 score is 10/10 in each of the eight reviewed criteria. This follow-up adds evidence for the player’s harvesting, movement, and storage. [Forester review](../Forester-grip-and-return/Independent-review.md)

## Natural sources and fuel

- The player used ordinary touch controls and automatic orbiting axes. Individual target records show three accepted hits for each tested tree or mineral deposit. Wood, stone, slate, metal ore and coal each yielded and transferred the expected 3, 6, 7, 8 and 9 bundles. Each source returned. [Five-resource gameplay](Five-natural-resources.mp4) · [Source ledger](Additional-verification.json)
- The original recording included nearby same-kind events in the wood and stone counts. The new recording counts hits on the specific world object and preserves the broader event count as a diagnostic. Its complete 148-frame playback covers both targeted depletions, pickups and returns. [Original QA log](Original-shared-kind-cue-count.log) · [Corrected gameplay check](Wood-and-stone-source-attributed.mp4)
- All four playable leads passed the approach, strike, recovery, movement cancellation and return-to-orbit checks for fuel. The paired views show those states for Characters 1 through 3 and the initial strike for Character 4. A separate uninterrupted capture completes Character 4’s case. [Characters 1–3 and partial 4](Fuel-pry-characters-1-3-and-partial-4.mp4) · [Character 4](Character4-pry-and-cancel.mp4)

The owner’s current direction has the lead use automatic orbiting axes for natural resources. Survivors use their approved two-handed axe and pickaxe. Liquid fuel uses the contextual pry. This records how the active beta implements those choices. Full approval still needs the corresponding canonical registry and actor bindings. [Independent review](Independent-review.md)

## Transfer and interruption

- The normal loading apron received 10 wood and 20 meat from the mixed carried load. Four stone stayed with the player until its shelf was available. Reopening the same save retained the exact balances, and waiting at the apron yielded zero duplicates.
- The earlier aisle fixture expected inside deposits and produced the same result before and after the forester patch. The current playable storehouse uses the loading apron for deposits and the interior shelf aisle for withdrawals.
- The interrupted tree reapplied the saved 0.300-second fall, released exactly three wood bundles and restored the same source after 300 simulation ticks. All 16 fence, gate and clear-snow sweep cases passed. The movement and transfer suites passed all 21 and 24 checks respectively. [Structured check results](Additional-verification.json)

The optional Character 1 companion missed two pickaxe swings from one starter-quarry approach on this runtime. Its casing and arm constraint shortened the actual pick trajectory relative to the face the route planner accepted. This failed route is preserved as a separate witness.

Full T09 approval remains open for the cross-view player and helper motion comparisons, interrupted and competing worksite cases, and the full independent C2–C5 review. The integrated performance test and test app remain scheduled after T10. [Coverage and remaining evidence](Independent-review.md)
