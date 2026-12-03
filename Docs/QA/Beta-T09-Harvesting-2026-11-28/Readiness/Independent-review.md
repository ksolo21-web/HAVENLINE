# T09 independent readiness review

## Harvest interruption and source return

The three staged Character 1 routes passed the scoped harvest sequence on runtime `cb3783a0240206f363c54912d88fa96c3545384f`. I decoded the full 475-frame file and visually inspected 36 distinct frames spanning the three routes. I observed withdrawal, the player holding position while the axe continued to orbit, the zoom change, a changed approach bearing, the source clearing, pickup and source return. No route defect was observed in those samples.

| Source | Zoom | Clear distance at withdrawal | Hits after the 70-tick pause | Pickup | Return after depletion |
| --- | --- | --- | --- | --- | --- |
| Wood | 1× to 2× | 4.29 m | 1 | 3 wood | 300 simulation ticks |
| Stone | 2× to 1× | 4.09 m | 1 | 6 stone | 300 simulation ticks |
| Metal | 1× to 2× | 4.04 m | 1 | 8 metal | 300 simulation ticks |

The trace records an orbit envelope of 2.71 m and three total contacts per source. The file is silent 640×360 footage at 15 fps, with separate staged routes in sequence. The frame samples establish the visible sequence. The trace establishes exact contact count, clearance, quantity and timing. The clip SHA-256 is `2beff86d59d3cd9df4da9a8b5c944f16062c20608ce85f20806c72d35e90b7aa`. [Playback markers](Prior-runtime-reentry/Playback.json) · [Gameplay footage](Prior-runtime-reentry/Approach-interrupt-return.mp4)

## First artwork candidate and fuel gameplay

GitHub readback bound runtime `0f31b4353ebf252bd20ebafe6be18622d3e10cc1` to Level 1 tree `cd29ba665028cdcc8602ed45d3ced241a35159f2`. The two changed scripts’ published SHA-256s match the local files and the source ledger. The pack brackets now use the existing shaped mesh and paint shader. The pry and donor use the existing paint shader, and fuel contact uses the existing glint sprite. The diff preserves inventory, contact logic, duration and cue timing. [Exact source diff](https://github.com/ksolo21-web/HAVENLINE/compare/cfbbf2124f8cba1a5ab4f48c3f014f8b12a224ed...0f31b4353ebf252bd20ebafe6be18622d3e10cc1) · [Candidate history](Candidate.json)

- The selected active-project artwork scan checked 207 files and counted zero findings under policy `a4e643aeb563b6f9cfda8b840c0651d13326eec8`. The report's approval flag remains false. [Shipping inventory](Shipping-inventory.json)
- The source-bound fuel test records 20 passing approaches across all four leads, with five bearings each. It measured 2,040 poses at 120 Hz and 80 contact samples, with a maximum contact error of 7.64 mm and zero tool-to-body mesh crossings in the recorded tests. [120 Hz fuel trace](Shipping-art-120Hz.json)
- The candidate's fuel boundary run recorded all 12 checks passing. These include canceling the pry when the lead hides or changes, awarding the last valid can once, rejecting replayed and invalid input, and restoring the donor once without granting extra cargo. The engine logged a canister texture UID warning and reported that it fell back to the texture path. [Published boundary checks](Salvage-boundaries.json)

The original inventory, 120 Hz trace and boundary evidence have SHA-256 digests `0bb67a0493cbaa9dd972549e3240ac9092e9da7a94483ff5975cedc468aa06ef`, `8e25e4a3e450080c1bac6eaf8c264892312e9da37f8dd155946d9a07d7a0380e` and `3395155c59f0c3873628cad4ae0f34519bf83721f0ab237907639275a69da5f8` respectively.

## First native fuel capture

The capture on `0f31b4353ebf252bd20ebafe6be18622d3e10cc1` records 220 frames at 3840×2160 and 60 fps over 3.667 seconds, using the Ultra fixed gameplay camera and a software renderer. I inspected all four 620×349 previews, three 530×370 unscaled native still crops, and twelve 510×360 native contact crops from frames 55–73, displayed at 340×240. I verified the native JPEG and MP4 blob hashes before extracting the crops. The original clip SHA-256 is `6d6832ab761726f3819991dd42db0e8303bf7e5cefe15fe1749d9ab647b23100` (Git blob `28701d94f76137a7a7b9fb06618503be2ae2b865`). The views show the donor at 10 fuel, the pry posed alongside the donor as its stock drops to 9, the HUD reading one carried fuel, and the orange can in the back mount after the actor withdraws and the orbit resumes. [First native capture ledger](Pre-fix-capture.json)

**Presentation finding on the first candidate.** The trace marks the contact sprite active during frames 59–64. The crops show the can ejection and stock change in that interval, but no discernible spark at the work face. T09-R06 requires a restrained dismantle/spark response that is readable at gameplay scale. A readable spark at contact still needs to be shown. [Frozen T09 requirements](https://github.com/ksolo21-web/HAVENLINE/blob/a4e643aeb563b6f9cfda8b840c0651d13326eec8/Docs/Production/T09/FROZEN_SCOPE.md) · [First contact marker](Pre-fix-capture.json)

I checked decoded audio metrics and event timing on the earlier runtime. Direct listening was unavailable. The observations are a scoped independent review. Reference-match scores and terminal approval remain unassigned. The software capture establishes native frame dimensions and cadence. The combined T10 performance review owns sustained device behavior.

## Contact-spark retest

I verified the exact patch on `e94f396f307e71d5e681772a6c2368f97391882a`, Level 1 tree `ada64caed25efd4c801e0a3c30904e2830ae9f36`. GitHub and local source matched. The only change from the first artwork candidate disables depth testing for the pooled glint and increases its sprite scale from .0012 to .0022. The contact position, cue duration, reduced-motion condition and resource transaction code retain their prior values. The shipping scan again reports zero findings in 207 checked files, and all 20 approaches pass with 2,040 measured poses. [Exact source fix](https://github.com/ksolo21-web/HAVENLINE/compare/0f31b4353ebf252bd20ebafe6be18622d3e10cc1...e94f396f307e71d5e681772a6c2368f97391882a) · [Shipping inventory](Shipping-inventory.json) · [120 Hz trace](Shipping-art-120Hz.json)

I independently verified the current recorded mix hash and decoded its two channels. It runs for 3.815 seconds and peaks at −10.1 dBFS. The cue ledger pairs pry and release at simulation time 1.283 seconds, with pickup at 1.867 seconds. Direct listening remains pending. [Fuel mix](Audio/Fuel-gameplay.ogg) · [Audio receipt](Audio/Fuel-gameplay.json)

**The recorded contact-spark finding is resolved on the retest candidate.** I verified the MP4 SHA-256 `ecd465c9ee9ccea8980bbcf531de1bb95d930923fd0ecaed3a99978fe8ea9f29` and inspected three 620×349 full-frame previews and seven 590×366 crops from the native clip, displayed at 290×180. A small gold star is visible at the near edge of the donor beside the glove in frames 59, 60 and 62. It is absent in the sample before contact at frame 57 and gone by frame 65. The stock count drops once from 10 to 9. The dropped can appears, the HUD increases by one at pickup, and the can is visible in the carry mount after withdrawal as the axe resumes orbit. The 3840×2160, 60 fps, 220-frame capture supports this fixed-camera Character 4 contact and carry sequence. [Retest capture ledger](Native-4K60/Fuel-art-native-4K60.json) · [Retest playback](Native-4K60/Fuel-salvage-4K60.mp4)
