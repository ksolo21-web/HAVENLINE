# T09 independent final motion follow-up

Reviewer `/root/critic`. I checked the published shader runtime `762ea57fd7b7376ea524977a6cd77ffb27e9f7b6` on review branch head `929fff3db24e885e18ac2f7cd5c92fcc807b0098`. This runtime includes the independently verified playable canopy repair, shader SHA-256 `c87769b4bf11e0f5ac2d93a469f464820ec747b3f7cd9b6febabd80ef555f7a7`. The current fuel pose scripts and assets remain the same as the earlier bound baseline, `9a7846a01c47dc484ebfcebfc17f28ce4fe4a7ab`. The separate `t09-pry-fit` experiments provide no active candidate credit.

**Final T09 approval remains blocked.** In a full fuel salvage cycle the held pry crosses non-gripping sleeve and forearm surfaces on every playable rig. Characters 3 and 4 also have recorded unintended head and torso crossings. This is a known, direct C2 clipping and C5 pose-integrity failure on the active candidate, even though its gameplay contact, fuel award and return to orbit work. No final 9.9/10 or exact 10 grade is assigned.

## Fuel contact and body clearance

I verified the 120 Hz live probe, the pose/skin intersection method and the measured character rows. `pry_pose_probe.gd` samples the actual played scene while the pry is working and visible. It captures the world bone transforms and the prop transform with the elapsed cycle, using the lead's actual motion component. `check_pry_clearance.py` skins the original GLBs from those transforms and checks the held pry mesh against weighted body triangles. The grouping excludes the gripping right hand and fingers, placing anatomical right forearm, upper arm, head, torso, opposite arm/hand and legs in separate tested groups. The >0.58 dominant-group face filter can miss boundaries between groups. A reported positive crossing is specific evidence against that named surface, not proof of a globally exhausted anatomy audit. Counts below are samples with at least one crossing per region. Different regions can fail in the same sample.

| Playable lead | Visible samples | Right forearm | Right upper arm | Head | Trunk | Max donor tip error |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 102 | 21 | 0 | 0 | 0 | 7.23 mm |
| 2 | 102 | 41 | 12 | 0 | 0 | 7.43 mm |
| 3 | 102 | 44 | 19 | 7 | 2 | 7.55 mm |
| 4 | 102 | 50 | 19 | 8 | 3 | 7.76 mm |

All four used actual joystick approach, completed the first cycle with exactly one donor debit, started and cancelled a second cycle before contact, and resumed the normal orbit. The 408 visible samples show negligible palm/socket error, and four sampled contact frames per lead remain within 7.76 mm of the live donor face. Those are separate passes for R04/R05 hand anchoring, credited donor contact and event/state synchronization. They do not supersede the unintended shaft/sleeve, head and trunk crossings that fail mandatory geometry and motion checks. Right forearm crossings begin within 0.233–0.325 seconds of a cycle across the rigs, and remain present during part of the recovery or next anticipation. Expect a candidate repair to preserve the donor contact and transactional assertions while clearing the actual non-gripping arm and body geometry in all four, with new 120 Hz traces and visual movement views.

I fully decoded the 35-frame Character 4 `pry-lit-4/Six-view-salvage.mp4` from the isolated diagnostic view setup. Its six actual azimuths are distinct (front, rear, both profiles and two quarters). It plays the current rig, held tool and live donor. The fixture hides HUD layers and changes lighting and viewer position for review. At frame 7 the held pry is visible and the ordinary orbit is paused. Frames 11–12 show the delivered action and the confirmed 10→9 stock change. Frame 15 shows recovery, followed by second preparation. Frames 21–34 show release before contact, continued movement and ordinary orbit restored with stock unchanged. I inspected all those phases and used the frame ledger to cross-check the visible state. The six-view movie gives positive direct Character 4 stage/readability evidence and has no coverage for the other three six-view rigs. The rigging skill requires full applicable movement and unclipped body/gear across those views. This successful physical transaction stays credited, while the dense body crossings reject a final motion grade.

## Live field mix and enemy-derived pickup

I verified the actual stereo `Field-mix.ogg` against its SHA and fully decoded all 22.298 seconds. The run captures the game's live `Field Output` bus through `AudioEffectCapture`, yielding 983,040 stereo source frames at 44.1 kHz and zero dropped buffer frames. The resulting lossily encoded Opus stream decodes to 48 kHz stereo. Its recorded peak is −4.5 dBFS and mean −24.4 dBFS. The trace contains 116 emitted events. It aligns live wood and stone strikes, drop and pickup, wolf posture and attacks, player hits and hurt, and the closing enemy defeat, meat drop and pickup. An exact wolf loses all HP through three recorded orbit turns, with one defeat and exactly two meat accepted. This passes the run's functional RF12/C3 loot-credit check and supports authored cue dispatch while music and ambience are in the field mix. It does not contain the fuel salvage, interrupted work or storage route sounds. This review interface does not accept audio input. Full subjective intelligibility, cue distinction and mix balance therefore remain unassessed. The live captured waveform and event dispatch are useful objective proof, with final listening requiring direct playback by a reviewer able to hear the output.

## Accessibility and native gameplay framing

All 95 recorded accessibility checks passed in the fresh candidate receipt. It includes seven emulated raster layouts plus seven larger-HUD variants, settings and state persistence, captions including the muted hazard cue, independent movement settings and direct touch interaction. The fixture declares keyboard as a supported input alongside touch. This receipt supplies no physical-device certification or separate keyboard harvesting route. Phone hardware and the combined performance/app pass use the owner's later T10 cadence.

I inspected the covered wood and 2× stone cases on the 420 × 980 cover raster. The fixed gameplay view retains the HUD status, controls, actor and target. At the repaired wood tangency the lead's whole body and axe direction remain visible against the near tree. At 2× stone the carry pack, cracked boulder and orbit are distinct without consuming the navigation area. The cover run credited exactly three accepted target-specific contacts per donor and the expected wood/stone/return results. This is direct C4 readability for the applicable captured cover route, in addition to the earlier 16:9 clips. It does not establish terrain/readability in every approach or a full fold/resume trace.

The fresh corrected inner rerun also passes its captured route at 730 × 790 with Character 4. I checked all six image hashes in each of the two raster receipts and inspected inner wood and stone moments against the cover views. The inner wood frame at phase 56 retains the complete body, contrasting axe and distinct tree at the previous canopy overlap. The 2× inner stone frame shows the physical timber pack, splitting rock and separate orbit sweep between the unobstructed HUD and touch areas. Target-specific results are three credited turns each, wood 3 and stone 6 picked up, both resources returned, and one attributed enemy hit. The first inner attempt intersected the Camp button because it supplied an off-layout synthetic touch origin. A second attempt reused the disposable profile and failed to restore its staged state. The final fresh-profile run uses the actual on-screen stick home and a verified successful live summary, which is the basis for this limited route pass.

## Media and exact evidence

| Evidence | SHA-256 |
|---|---|
| `a11y-current/Accessibility.json` | `78c948d647b903af5f2621c3b5e7cc2a04fb7b04a653e007873d595627f9df8a` |
| `cover-portrait/Playback.json` | `0702e74f05394ecf6750a870572dbe36c4c03a89c6502c6f644b891eee3334ec` |
| `inner-portrait/Playback.json` | `bbab40c61d292f39bbecd449c0f61c3734b40d62ec507ae3a8ad7c301d3a6b4f` |
| `Field-mix.ogg` | `76ee504be78a89c625ef7a04344ff2a2ca21691d30945b69ffd397fa11beed72` |
| `Field-mix.json` | `5de3044296151883ee8a94b5ccfe15d5b1aca0874cd4bd289b519bc33ab229d3` |
| `Pry-120Hz.log` | `814f422950dc3b2c1b11b0fcd8eb19eaeafeeb1b9bfc416f688c4274f6470038` |
| `Pry-clearance.json` | `d523e694c45ca2423db0f715ab8406e98adef0b87290f17521b88a5c50ff1bad` |
| `pry-lit-4/Six-view-salvage.mp4` | `8ed914f3024e24287ecb8479a29ceb5fb87872ad864db1e4fad7511d31273079` |
| `pry-lit-4/Frames.jsonl` | `8bf068f6886ed189281decdfdfbed208f394279010303ef13907548c1381f018` |

The visible successful salvage sequence and the geometric failure describe the same active motion. Approval remains blocked until that repair and the rest of the applicable independent evidence pass. Earlier scoped orbit, worker compatibility, storage and sightline passes retain their documented scope.
