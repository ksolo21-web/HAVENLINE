# Hand tool lengths, Meshy axe and pickaxe (2026-11-30)

Owner: Compass (design). Implements: Forge (code), Loom (hand pose and grip sockets). Tests: Warden.
Kaleb's request, via Alfred: "maybe a little smaller" than today's 0.95 m axe and 1.09 m pickaxe.
Binding rules from `Docs/Production/REFERENCE_ACCEPTANCE_POLICY.json` on main 172d3b56: the Meshy tools are used exactly as authored, with no thinning; scale is uniform (max/min axis ≤ 1.001); and grips are scored on natural seating with no full wrap required. Kaleb's words: "The hand probably will not fully wrap around it but nether will a human hand it its to big. it just have to look natural and function properly."

Code references are to 0.10.8, `origin/alfred/t10-0108-save-regress-2026-11-30` @301f835a, under `HavenlineLevel1/`. That code is not on main.

## 1. Final numbers

| | Axe | Pickaxe |
|---|---|---|
| Source | `assets/tools/axe-meshy.glb`, sha256 a7f2d7f1…7064 | `assets/tools/pickaxe-meshy.glb`, sha256 bd7ee079…c623 |
| Length in model space (Y extent, butt to head top) | 1.903081 | 1.902848 |
| Today in game (T09 at ×1.357) | 0.95 m nominal (0.964 m measured) | 1.09 m nominal (1.086 m measured) |
| **Final length** | **0.85 m** (−10.5 % of nominal) | **0.98 m** (−10.1 % of nominal) |
| **Uniform scale S** (all three axes) | **0.446644** | **0.515017** |
| Butt in model space | y = −0.9520 | y = −0.9519 |
| Lower-hand centre from butt | **10 cm** (model y −0.728) | **23 cm** (model y −0.505, on the leather wrap) |
| Upper-hand centre from butt | **30 cm** (model y −0.280) | **50 cm** (model y +0.019, on the bare shaft) |
| Grip midpoint from butt (`grip_mid`) | 20 cm (model y −0.504) | 36.5 cm (model y −0.243) |
| Allowed hand-centre window from butt | 8–34 cm | lower hand 16–30 cm; upper hand 44–59 cm |
| Handle centreline at the grips (model X, Z) | X +0.445 at the lower hand, +0.330 at the upper hand; Z 0 | X +0.220, Z 0 |
| Shaft direction between the hand points (model) | (−0.115, 0.448, 0), which is 14.4° off model +Y because the handle curves | model +Y (≤1°) |
| Handle size at scale, lower hand (Z × in-plane) | 137 × 183 mm, oval | 136 mm, round |
| Handle size at scale, upper hand | 123 × 152 mm, oval | 118 × 110 mm |
| Head and blade start, from butt | 42.5 cm (blade begins at model y ≈ 0.0) | 66 cm (head at model y +0.33) |
| Distance from grip midpoint to tool tip | 65 cm (today's T09 axe: 65.2 cm) | 61.5 cm (today's T09 pickaxe: 73 cm) |

Measurement: exact plane cross-sections of the meshes (trimesh) and Warden's `/workspace/warden-c1v4m/v6-prestage/tool_handles.py`. Warden's grip zone at these scales is 169 × 129 mm for the axe and 135 × 130 mm for the pickaxe, which agrees with the table.

## 2. Why 30–40 mm handles are not a target

A 30–40 mm handle is a realistic adult-hand figure. These are cartoon tools held by a cartoon hand, and under policy the handle thickness is fixed by Kaleb's Meshy files, with no thinning. Scale alone cannot reach that range: a 40 mm axe handle would need S ≈ 0.13, which makes the axe 0.25 m long.

Compared with the hand, the new sizes are an improvement:
- **Coat A hand (1.90 m player, c1_coatA_mobile_rigged.glb):** 200–220 mm long and about 88 mm thick. Knuckle span is 98 mm between joint centres (about 115 mm across the mesh), and the fingers are 63–74 mm from the base joint to the tip joint.
- **Today's in-game T09 handles:** about 193 mm (axe) and 195 mm (pickaxe).
- **New handles:** 110–183 mm. Every hand section is thinner than today's.
- **At Loom's provisional 0.747:** the axe would be 1.42 m long, with a grip of about 225 × 280 mm, larger than the hand itself.

So 10 % shorter does not break the grip, and the lengths stand. The pass rule for fit is the policy's natural-seating floor (§4, G1–G3), not a diameter band.

## 3. Loom's 0.747 data (right palm 4.8 mm gap; pickaxe ring and pinky 13 mm off)

**Is the handle too thin?** No. At 0.747 the handles are about 1.7 × thicker than at the shipping scales. Thickness was not the cause, and making the tool bigger to close the gaps would go against Kaleb's "smaller".

**Is the grip point off?** Yes, on the pickaxe. Its handle has two sharp steps in radius:
- butt collar to wrap at model y ≈ −0.78, model diameter 0.302 → 0.272;
- leather wrap to bare shaft at model y ≈ −0.24, model diameter 0.265 → 0.230.

At 0.747 each step is about 0.016 × 0.747 ≈ 12 mm of radius. A hand that straddles a step has its ring and pinky on the thinner side, about 12–13 mm off. That matches Loom's reading. Fix: each hand sits entirely on one section. The lower hand goes on the wrap (y −0.76 to −0.26), and the upper hand goes on the bare shaft (y −0.22 to +0.30), using the hand centres in §1. At S 0.515017 the remaining steps are 8 mm radius (collar) and 9 mm (wrap/shaft). Keep the whole hand off them.

**Is a pose fix needed?** Yes, on both tools. This is Loom's job. The 4.8 mm right-palm gap is a seating offset: the palm point is not on the handle surface. Every hand section shrinks from 0.747 to the shipping scale:
- axe: radius about 45–55 mm smaller;
- pickaxe: about 35–45 mm smaller.

A pose tuned at 0.747 would therefore float everywhere at the shipping scale. Re-solve the contact-limited fist (fist_cf) at S = 0.446644 (axe) and 0.515017 (pickaxe) on the sections listed in §1:
1. Seat the palm on the surface. Grip socket = palm point + palm normal × local handle radius, measured as closest distance and not an average radius.
2. Close each finger until first contact and stop. Full wrap is not required, and for these diameters the fingertips will not meet the thumb.

Contact rule (policy fist_cf and tool_grips), max gap 1.0 mm, 0 mm penetration at 0.1 mm resolution:
- thumb pad: to the nearest of palm, index or middle;
- index, middle, ring and pinky pads: to the nearest of palm or thumb;
- palm and every finger pad facing the handle: within 1.0 mm of the handle.

## 4. Acceptance tests (pass or fail)

| ID | Test | Pass |
|---|---|---|
| L1 | In-game axe length: world AABB of the axe-meshy mesh along the shaft, measured on the shipped node | 0.85 m ± 0.01 |
| L2 | In-game pickaxe length, same method | 0.98 m ± 0.01 |
| S1 | Every axe and pickaxe node, in hand (`character_kit.gd`), on the back (sheath) and in orbit (`weapon_orbit.gd`): max(|sx|,|sy|,|sz|)/min(…) of the global basis scale | ≤ 1.001 |
| S2 | The scale value itself | axe 0.446644 ± 0.5 %; pickaxe 0.515017 ± 0.5 % |
| S3 | Files used | Hand and orbit both load axe-meshy.glb (sha a7f2d7f1…) and pickaxe-meshy.glb (sha bd7ee079…). axe-field-grip.glb, axe-thin-grip.glb and T09 axe.glb/pickaxe.glb are not used for held or orbit tools. |
| H1 | Hand on the handle: each palm-socket point, projected onto the shaft, lies inside the windows in §1 for every frame of chop, mine and carry | axe 8–34 cm from the butt; pickaxe lower 16–30 cm, upper 44–59 cm |
| H2 | No hand on the head: closest distance from any hand vertex to the head or blade region (axe model y > 0.0; pickaxe model y > +0.33) | > 0 mm, no contact |
| G1 | Handle penetration (score_hands.py) | 0 mm at 0.1 mm resolution |
| G2 | Palm and each finger pad facing the handle, closest distance (score_hands.py) | ≤ 1.0 mm |
| G3 | fist_cf contact mapping (thumb to palm, index or middle; others to palm or thumb) | ≤ 1.0 mm, 0 new intersections |
| C1 | Idle and sheathed: lowest world vertex of the tool above the ground top (y = 0), every frame of idle, walk and run | ≥ 0.05 m |
| C2 | Swing: lowest world vertex over every frame of chop and mine, sampled at ≥ 60 Hz, on the player (Coat A, 1.90 m) and on a 1.75 m survivor | ≥ 0.00 m (no ground penetration) |
| C3 | Orbit: lowest world vertex at ground-pass height 0.28 (`desired_height`) | ≥ 0.10 m |
| E1 | Evidence | Close-up renders at the in-game camera for both hands on each tool, plus a 1 × game-camera frame of idle, chop and mine |

Expected margins, as a guide and not a substitute for the tests:
- **C3:** the tool lies flat, so its half thickness is 0.2258 × S = 0.101 m (axe) and 0.116 m (pickaxe). The lowest point is 0.179 m and 0.164 m above the ground.
- **C1:** the Meshy model origin is at mid-length, so the tool reaches 0.425 m (axe) and 0.490 m (pickaxe) below the sheath socket.
- **C2:** the distance from grip midpoint to tip is no longer than today's (axe 65 vs 65.2 cm; pickaxe 61.5 vs 73 cm). A swing that clears today should clear with these tools.

## 5. Design notes

- One size per tool everywhere: hand, back and orbit. The back carry grows from today's 0.72 m sheath length to 0.85 m and 0.98 m.
- The orbit tools shrink from 1.42 m and 1.59 m (non-uniform today) to 0.85 m and 0.98 m. The hit anchors AXE_HEAD, PICK_HEAD, AXE_EDGE, PICK_TIP, AXE_OUTER and PICK_OUTER are in model space, and the head stays on the measured Reference B radius, so reach and hits do not change. Only the shaft ends further from the player. If Kaleb wants the orbit tools to stay at their current size, that is an orbit-only uniform scale (axe 0.7466, pickaxe 0.8375). That would be his call, and it still passes S1.
