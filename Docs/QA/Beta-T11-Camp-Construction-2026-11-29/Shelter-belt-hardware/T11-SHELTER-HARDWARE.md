# T11 | Shelter clearance against fitted conveyor hardware

**The candidate shelter clears the assembled conveyor hardware in the eight-route paid-camp fixture.** The closest inspected mesh bounds are 0.837 m away in the ground plane, at a fitted corner deck. The closest fitted support feet are 0.951 m away. This follows the [nominal belt width screen](../Shelter-belt-width/T11-SHELTER-BELT-WIDTH.md) and checks the pieces that can extend past a belt's centerline or nominal width.

| Inspected category | Bounds checked | Closest conservative gap |
| --- | ---: | ---: |
| Shader-fitted decks and guards | 91 surface instances | 0.837 m |
| Shader-fitted support feet | 54 surface instances | 0.951 m |
| Generated sideguards and cradles | 3,780 triangles | 1.018 m |
| Static fittings (incl. widened trestles, drives and rollers) | 262 instances | 1.035 m |
| Standalone fittings and receiver geometry, observed pose | 15 meshes | 4.155 m |

The headless probe uses source placements rather than GPU readback. It mirrors the horizontal portion of the native fitting shader, including packed width steps, left-hand corners, extended feet and omitted foot fragments; 143,553 source vertices were projected. Every inspected mesh/triangle stays inside the corresponding bounds, so the measured gaps are lower estimates under that projection model. The movable fittings were checked at the observed pose only. There were no unclassified fitted surfaces. The probe does not measure freight itself, GPU pixel output, a real purchase or the full travel of moving fittings.

Exact native runtime `cec9ec89096b4e2bfb7494456f6b4a0c06da8980` (Level 1 tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`) plus the isolated shelter-aware conveyor overlay. Proposed shell `Rect2(-4.89, 1.055, 2.78, 2.54)`; fixture digest `dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e` unchanged. Run `bash run.sh` with `T11_LEVEL1_PROJECT` (patched isolated project) and `T11_PAID_FIXTURE` (known synthetic eight-route save); the runner copies it into a new disposable profile.

This makes the tested fixed shell a viable candidate for the unchanged-route handoff. It is not clearance approval for alternate or moved sites, independent art review, physical performance or approval to bind a live offer.
