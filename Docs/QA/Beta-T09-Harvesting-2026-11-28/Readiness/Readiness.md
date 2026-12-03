# T09 review candidate

Candidate `e94f396f307e71d5e681772a6c2368f97391882a` contains the compact pack and the four current playable rigs. Characters 1–4 gather and fight with automatic orbiting axes. The survivor keeps the two-handed axe and pickaxe. Fuel uses the contextual pry.

The current fuel mount uses Havenline's authored pack bearer and paint shader. The fuel contact cue uses the existing gold glint, sized to read from the fixed gameplay camera. The exact Level 1 shipping inventory reports zero findings in 207 checked text files. [Source inventory](Shipping-inventory.json) · [Independent review](Independent-review.md)

- All 20 fuel approaches passed across 2,040 samples at 120 Hz. Twelve boundary checks cover hiding the actor, swapping leads, the last valid can, replayed and invalid pickup input, and countdown restoration. [Contact trace](Shipping-art-120Hz.json) · [Fuel boundary checks](Salvage-boundaries.json)
- Wood, stone and metal each passed withdrawal, a pause outside the measured sweep, re-entry from a different bearing, pickup and the five-second source return. The earlier candidate has the independently inspected 475-frame normal and pinch replay. The new candidate passed the same input trace. [Current trace](Current-harvest-reentry.json) · [Rendered replay](Prior-runtime-reentry/Approach-interrupt-return.mp4)
- The current candidate passed 16 fence cases and 95 emulated accessibility checks. Mixed storage and cold resume preserved 17 fuel, 10 wood and 20 meat in storage and four stone carried. [Regression results](Focused-regressions.json)
- The fixed gameplay camera captured 3.667 seconds of true native Ultra 4K frames at 60 simulation frames per second. Four distinct native stills show approach, impact, pickup and return to the axe. The unscaled contact crops show the first candidate on the left and the corrected spark on the right. [Video](Native-4K60/Fuel-salvage-4K60.mp4) · [Contact comparison](Native-4K60/Fuel-contact-comparison.jpg) · [Source and playback receipt](Native-4K60/Fuel-art-native-4K60.json)
- The current candidate's recorded fuel mix and objective mixer tests cover contact, fuel release, pickup and resumed orbit. The recorded stereo mix reaches -10.1 dBFS. [Recording](Audio/Fuel-gameplay.ogg) · [Audio receipt](Audio/Fuel-gameplay.json)

## Sign-off status

The tested beta is ready for the remaining independent review. Full T09 approval awaits the complete C2–C5 reference comparisons and source-bound review records, direct listening, and owner visual sign-off. Remaining visual coverage includes the prescribed tool views, the complete whole-frame reference comparison, and the applicable non-fuel action and survivor compatibility playback. Objective audio routing and output passed on this candidate. Combined performance and the test app follow the T10 schedule.

[Locked approval rules](https://github.com/ksolo21-web/HAVENLINE/blob/a4e643aeb563b6f9cfda8b840c0651d13326eec8/Docs/Production/REFERENCE_ACCEPTANCE_STANDARD.md) · [Frozen scope](https://github.com/ksolo21-web/HAVENLINE/blob/a4e643aeb563b6f9cfda8b840c0651d13326eec8/Docs/Production/T09/FROZEN_SCOPE.md)
