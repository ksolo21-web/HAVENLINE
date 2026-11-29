# Independent Character 1 companion hard-case clearance follow-up

Builder /root. Independent reviewer /root/motion_critic. Runtime `0bae1f3a1de995398383def8a39283649c8cb61e`, project tree `f91092660d28030382e88770ee3b575823419f56`. This is further scope on the optional mining companion. The original exact normal/pinch starter-quarry receipt remains unchanged at SHA-256 `8128a8267727951c5481d3e13e68d9e14ddb4e33ff0a283f010d7b2f9d6d2cf3`.

**C5 clipping fails for the two added ore/slate scenarios.** The normal/pinch starter quarry still has its separately verified functional contact and worksite-readability results.

## Method

Each exact candidate and its unchanged-model baseline were sampled at 120 Hz through 186 working poses on an ore donor and a slate donor. Both setups use the 135° incoming approach selector. Each runtime selects its own work position using its native routing and scene geometry. The baseline is the earlier companion source from `9a7846a01c47dc484ebfcebfc17f28ce4fe4a7ab`. The two candidate sources have the same Character 1 skin and physical pick GLBs. Candidate comparison therefore covers representative reachable in-game poses on both source versions. It does not isolate a single code line with an identical fixed stance.

The scan reconstructs skinned positions using the imported joint names, base vertex weights, inverse binds, engine-captured world bone transforms and actual tool transform. It tests skinned and pick triangle edges in both directions with strict interior intersection, using conservative arm/forearm and glove masks. A glove crossing around the intended grip is expected. Forearm-weighted faces may include the cuff transition, so independent non-grip witnesses below isolate crossings with the pelvis, chest and head regions. This is a physical-surface assessment of the tested pose set and first character mesh primitive, with no new exact ore/slate playback grade assigned.

## Comparison

| Surface category | Baseline poses with intersections | Repaired poses with intersections | Repaired interval |
|---|---:|---:|---|
| Non-arm body mask, ore | 10/186 | 54/186 | Samples 1–28 and 161–186 |
| Non-arm body mask, slate | 0/186 | 89/186 | Samples 1–28, 101–135 and 161–186 |
| Right forearm-weighted region, both materials | 372/372 | 372/372 | Continuous |
| Left forearm-weighted region, both materials | 181/372 | 141/372 | Ore 92–161, slate 91–161 |

The repaired pick crosses the non-arm surface in 143/372 samples versus 10/372 on the baseline. The persistent right forearm overlap was present before the contact repair. The left forearm has fewer affected sample poses after the repair, while the location in the cycle and depth of tested crossings change.

I independently resolved the intersecting pair IDs, exact world edge-to-triangle points and mapped vertex influences for representative frames.

- Ore sample 12, 0.100 seconds into the action. The repaired pick has 227 pairs crossing pelvis-weighted avatar triangles. The intersection points are 6.9–20.3 cm from the nearer designated grip. The baseline has zero such pairs at the same sample.
- Slate sample 131, 1.092 seconds. The repaired pick has 284 pairs crossing chest- and head-weighted avatar triangles. These points lie 19.2–30.1 cm from the nearer grip. The baseline has zero such pairs at the same sample. This is physically distant from the intended clasp.
- At ore sample 25, corresponding right forearm-weighted intersections are 3.6–7.6 cm from the nearer grip on the repaired pose. In slate sample 133, the left forearm crosses the repaired tool 3.8–7.0 cm from the grip. These distances identify which cuff and arm region to inspect. The exact pelvis and head/chest intersections already fail clearance independently of any sleeve classification ambiguity.

Source-bound records are `body/Clearance.json` SHA-256 `7e7d559688328330a022cea27dc682c8a3dea5e2425caaf945162cd70c8efb13`, `body-baseline/Clearance.json` SHA-256 `1b67b1afcc7a1632ae17bd9a8229e5adc3b78e551bd977c6e1e0ce70add4bf4e`, and `Independent-hard-case-face-witnesses.json` SHA-256 `f4a4cf9e0f36e59ef3eb7122a6dedfff1853f483f8037e15e4a24754cc6ffdfb`. The latter records physical triangle identifiers, affected bone regions, pick-local bounds and distance from the nearer grip for exact samples.

## Disposition

The revised stance and swing solve the demonstrated quarry mine miss and keep first swept hit timing aligned. The guard and recovery in the harder routes still need a path that clears the body, and the grip should be evaluated against the physical cuff and glove surfaces. Check the revised path on the same source shapes, keep the first raw hit and credited strike aligned, and retest body and both sleeve surfaces through preparation, delivery and recovery. Two-angle close playback on the ore and slate poses remains necessary for a visual review. No source or earlier receipt was changed by this review.
