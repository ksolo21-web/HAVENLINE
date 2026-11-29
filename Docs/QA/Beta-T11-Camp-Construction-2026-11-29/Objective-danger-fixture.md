# T11 Inner Objective with a sustained danger warning
The test invoked the existing native "Wolves nearby" banner from the isolated paid-conveyor fixture and kept it on during layout. This is a HUD stress input, not the real wolf handoff, combat routing, pathing, or animation. The same authored shelter and eight paid routes were used; save bytes did not change.

A first capture passed geometry checks but was rejected in pixel review because the warning had not painted. The repaired capture holds the warning across process frames before drawing and displays the actual native warning. The warning moved the actual Objective 31 logical units downward. The compact mode kept its 2× inspection fit; expanded details could coexist with shelter status and complete foreground only at 1× effective in the tested configuration. Requested zoom stayed 2×. When the injected warning cleared, Objective returned to its prior placement. All 72 checks passed, including the existing Escape/Hide input lifecycle. Screen-space validation and a single static rendered image do not certify motion.

The window was 2184 × 1968; 3D was scaled to 1/6 at draw using Mesa software rendering and reduced shadows. Do not count this as device, performance, audio, live purchase, combat, or final visual approval.

[Rendered warning](T11-objective-danger-fixture.jpg) · [Machine receipt](Objective-danger-fixture-receipt.json)
