# Survivor hunting tools, 360° references and rigging

Effective November 29, 2026. Kaleb requires proper hunting equipment, its 360° render coverage and proper survivor rigging to be added to the task plan now that survivors can hunt.

**T21 owns the hunting equipment/action contract. T23 owns its survivor-specific rigs and animations. T31 integrates hunters with the rest of the working population.** These are new acceptance obligations inside existing tasks, with their original IDs, dependency edges, states and historical approvals preserved.

## Current source and the actual gap

The selected gameplay source at `fad3af0a45e94262737077ae513827b5042adb41` already contains survivor hunting approach, strike and pickup states. `field_survivor.gd` calls `actor.pose("chop", …)` during the hunt and checks the moving blade against the wildlife surface. `field_human.gd` loads the existing survivor model/skeleton and instantiates the axe and pickaxe used for work. These are source observations, not a new runtime or rig-quality approval.

The work therefore adds a **dedicated, selected hunting kit and hunting-specific action profile**. It must preserve the survivor's ordinary woodcutting and mining actions. A generic attack permission, a skeleton in a file, or a chopping action that produces meat cannot certify the new hunting equipment and its complete motion set.

The inspected male survivor GLB has one skin and 18 joints, including palms and toes, with no individual finger joints and no embedded animation clips. Its motion is driven procedurally by the current human/forester code; zero embedded clips does not mean the actor has no animation. Preserve that usable foundation and evaluate the controls, visible grip and deformation needed by the selected hunting tool. The female survivor has existing static references; the bounded current `assets/settlement_people` inventory did not contain a female-survivor GLB. Neither observation grants a rig-quality pass.

Planning base: PR109 at `4bce3d6f5faeb9258e26f0fc810bc85773d47d36`. Current reviewed actor-art branch: PR110 at `d90befebc213c80162fd6025605656c395650870`. Main remains the distinct consolidation source at `a4e643aeb563b6f9cfda8b840c0651d13326eec8`. Use the [exact source bindings](SurvivorHunting/2026-11-29/SOURCE_BINDINGS.json) and [bounded equipment/reference audit](SurvivorHunting/2026-11-29/ASSET_AUDIT.md); re-resolve live heads and active path ownership before production editing.

## Concrete starter-kit proposal

No specific survivor hunting weapon or ammunition policy was found in the inspected decisions. The following is an **authored starting proposal**, ready for design development; it is not an owner-approved final loadout, a video-observed survivor kit, or completed art.

| Proposed item | Required asset and rig work | Required use-state proof |
|---|---|---|
| **Stylized hunting bow** | Standalone consistent 360° design; readable grip and limb/string construction; correct native scale, pivot and attachment points; functional bow deformation and string controls. | Carried, readied, drawn, aimed, released, recovering and stowed; stable hand contact and clearance from coat, cuffs and carried resources. |
| **Arrow / projectile** | Matching standalone 360° design with readable shaft, nock, head and fletching; native projectile origin/orientation and collision representation. A rigid prop need not be given an unnecessary skeletal rig. | Drawn from the quiver, nocked, held against the string, released into real flight, hit/miss and terminal disposition. No duplicate arrow left in the hand and in flight. |
| **Quiver and mounting straps** | Standalone 360° design, clear attachment hardware and fit on each relevant survivor body; bounded secondary motion if used. Choose and test the mount against the existing large/mixed cargo presentation. | Empty/full presentation under the selected ammunition policy, reaching for an arrow, loaded/unloaded locomotion, crouch/aim and meat carrying without clipping or hidden cargo. |

Keep the established stylized winter materials, chunky readable forms and equipment language. Existing enemy/reference props can inform geometry and materials where the audit supports them; their faction, behavior and approval do not automatically transfer to a friendly survivor. Spear, rifle and harpoon candidates remain reference alternatives, not extra starter-kit requirements.

The actual **Atlas Bandit Archer hands/gear sheet** supplies useful front/rear bow and quiver design references. Reuse that design basis where it passes the new survivor fit review, then complete the missing prop angles and functional states. It does not supply a complete standalone arrow or eight-angle hunting-kit package. The separate `buy_defense_bow` asset is a floor purchase tile with an icon, not a handheld bow model. Existing male-survivor satchel straps and the female survivor's backpack/braids make the archer's back-mounted quiver placement an unproved adaptation; inspect the chosen mount with real bodies and full cargo. Exact paths and visual-review limits are recorded in the asset audit.

Before implementation, freeze the selected tool family, handedness, attachment placement, supported prey, target/release/contact rules and ammunition policy. Visible arrows do not by themselves create a new consumable resource or prove unlimited free ammunition. Prices, stock/replenishment, recovery, range, damage, draw/recovery timing and unlock levels remain explicit design/economy decisions. This update does not add traps, a butchering subsystem, mandatory rare prey or a new player attack control.

## Required 360° render package

For **every selected hunting-tool asset and every authored appearance-changing upgrade**, deliver one internally consistent eight-angle sequence at 0°, 45°, 90°, 135°, 180°, 225°, 270° and 315°, with fixed scale, lighting and comparison framing. This means eight views of one design. Preserve asymmetric details; mirrored front views do not supply missing backs or opposite sides. Keep the complete silhouette visible and include top/underside closeups wherever those eight views cannot reveal a necessary construction or contact detail.

For the proposed starter kit, this is **three separate prop sheets and 24 directional views**, plus the following supplementary boards:

- **Functional details:** grip, arrow nock/string contact, release path, quiver opening, strap/mount and any moving parts. Show bow undrawn and at full draw; a rigid arrow does not need invented deformation states.
- **Survivor fit:** held/ready, aiming/full draw, stowed and full mixed-cargo views on every introduced hunting-capable survivor variant. The existing male and female survivor references are both in scope as design inputs; a male-only native implementation does not certify the other body.
- **Gameplay readability:** the equipment and hunter at the normal gameplay camera, beside appropriately scaled prey and the existing camp/props. A studio closeup alone cannot clear occlusion, scale or visual-noise problems.

Bind each sheet to its design/source path and hash, exact version and reviewer. Reuse a prior view only when an independent review confirms that its actual design, angle and use-state satisfy the new requirement. A purchase-pad icon, an enemy's two-view weapon detail, or an unrelated static score is not a complete survivor hunting-tool turnaround. Keep rejected versions and their dispositions.

These are required **future render deliverables**. This planning change generates no new tool images and approves no inferred or unreviewed view.

## Native asset and rigging sequence

1. **Freeze the reviewed design.** Bind the selected tool sheets, survivor references and explicit authored adaptations. Keep art/design approval separate from native asset and runtime approval.
2. **Prepare clean native assets.** Inspect generated/imported geometry, topology, normals, materials, scale, origins and separate moving pieces. Preserve approved silhouettes and textures. Repair or replace a poor input before rigging; do not rely on an automatic rig to correct unsuitable geometry. Retain editable source and the exact exported GLB/runtime identities.
3. **Fit the survivor and equipment together.** Inventory the actual skeleton, joints, clips, rigid props, garments and attachment sockets. Author stable shoulders/elbows/wrists, appropriate thumb/finger or glove contact, and tool-specific hand targets. Include missing controls required by the selected use; do not silently mark absent capability as a pass. Preserve ordinary gather/carry actions and actor identity.
4. **Build the complete hunting action set.** Author the relevant anticipation, aim, release/contact and recovery, with coherent lower-body support and natural starts/stops/turns. Retargeting or procedural layers must be judged on each actual survivor body, not only on the source animation. Bow limbs/string, arrow handoff and quiver fit need their own functional checks.
5. **Integrate with authoritative gameplay.** T21 binds the real contact/projectile event and target rules; T23 supplies the visible matching action. T31 handles job and target coordination. Check actual imported Godot behavior in `HavenlineLevel1`, not only a DCC preview.

No hunting tool or action inherits the standard lead's [orbit-speed upgrades](WEAPON_SPEED_PROGRESSION.md). Survivors physically hold and use their tools with appropriate hands; the lead's orbiting profile and other playable-lead, pet and vehicle kits remain separate.

## Full hunting motion and transition coverage

| Phase | Required natural behavior and transition evidence |
|---|---|
| Prepare and equip | Leave ordinary work cleanly, secure existing tool/cargo, equip the hunting tool and acquire an eligible target without a pop or duplicate attachment. |
| Search and approach | Purposeful look/turn, curved feasible approach, acceleration/deceleration, supported walking/running and weapon-ready posture; no repeated twitch retargeting or endless pursuit. |
| Settle and aim | Match stance and aim height to the reachable prey; preserve two-hand/string contact as applicable, shoulder and wrist alignment, stable knees/feet and terrain support. |
| Attack and recover | Complete draw/anticipation, release or real melee contact, follow-through and recovery. Align visual release/contact, projectile ownership, damage and sound to the authoritative event. |
| Miss, obstruction and interruption | Show a genuine miss, blocked shot/contact, fleeing/unreachable target, target loss, cancelled draw, recall/job interruption and existing hit/casualty transitions; no invisible damage or unsafe attachment jump. |
| Collect and carry | Stow or secure the weapon, approach the actual meat drop, reach/pick up, transition to the correct loaded gait and return through valid routes without gear/cargo clipping. |
| Deposit and resume | Transfer meat once to the proper storage/processing route, return to an appropriate hunting/work/idle state, and retain ownership through save/reload and the existing recovery rules. |

The sequence remains automatic under the existing controls. Cover simultaneous hunters, the player and pets contesting a target/drop, full storage or a fully loaded visual stack, blocked gates, moving prey, day/night populations and the current loss/recovery policy. Do not introduce a survivor carrying cap or new logical inventory slots to make quiver placement easier. Keep friendly pets, survivors and non-meat machines out of the prey classification. Passive prey remain nonaggressive at night; night population changes do not turn them into attackers. Small optional prey, flying/climbing targets beyond supported reach and unselected weapon families require honest eligibility/abort behavior.

## Rig and animation acceptance

Use a **separate critic** on the exact native candidate. Review full real-time and slow cycles and transitions from front, back, both sides, front three-quarter and rear three-quarter angles, with full-body context and useful hand/tool, garment and lower-limb closeups. Static 360° images and a few attractive poses cannot approve a rig.

Maintain the complete **part × clip × check ledger**: every actual joint/control and left/right body part, garments and attachments; transforms, deformation, clearance and temporal behavior for each required clip; plus loop pose/velocity continuity, contact, motion intent, preservation, skeleton/animation integrity and exported runtime integrity. Inspect at least eight phases plus true extrema and full playback. Check intervals between keys; scan at 120 Hz where the evaluator supports the required surfaces. Unsupported mandatory checks remain untested and cannot produce a pass.

For procedural motion, inventory the equivalent named action states, complete time ranges, driver/source versions and controlling parameters alongside imported clips. Capture and evaluate their actual posed surfaces in the runtime. A zero-clip GLB or a GLB-only checker cannot omit procedural hunting/gait coverage or certify it without observing the executed motion.

Specifically inspect both hands and grips, shoulder/elbow/wrist flips, string/arrow alignment, sleeve/cuff clearance, quiver straps and mixed cargo. Inspect both knees, ankles and feet from front/rear and both sides: stable tracking and stance width, grounded support, heel/toe roll and functional forefoot bending where natural motion requires it, stride/travel agreement, no skating, penetration, floating or boot/garment intersections. A named toe bone or positive minimum foot height is insufficient. Preserve the actual playback mode; in-place approval does not also approve traveling root motion.

C5 is mandatory for T21/T23 and any affected actor/motion scope. Use the union of applicable reference, action and specialist critics, with actual listening for audio and actual device evidence for device claims. Apply the [current reference acceptance policy](REFERENCE_ACCEPTANCE_STANDARD.md): final reference-sensitive dimensions at least 9.9 unrounded; stronger exact-10 gates preserved; every mandatory check passes. The rigging skill's generic lower floor cannot weaken Havenline's current policy. Repair findings and rerun affected checks on the new exact export; preserve failures and reopen approvals when defects emerge.

Changes to shared skeletons, weights, pivots, attachments or procedural drivers invalidate the affected earlier motion evidence. Retest existing idle, locomotion, woodcutting, mining, carrying/deposit and other affected clips/states alongside the new hunting actions. A clean bow release cannot compensate for a broken work grip, coat deformation or loaded gait.

## Existing tasks and registry reconciliation

| Task | Bounded responsibility |
|---|---|
| **T21** | Select/register hunting tools, eligible prey and meat acquisition; own action/contact/projectile behavior, misses and weapon progression. Own any new hunting-tool assets not supplied by a historical asset task. |
| **T23** | Survivor-specific equipment fit, capability and action profiles, rigging, complete hunting/collection/carry cycles, identity and interruption/recovery. |
| **T31** | Multiple hunters, target/drop reservations, avoidance, job switching and integrated population/cargo safety. |
| **T06 / T07 / T08** | Shared humanoid/contact contracts, automatic action/input selection, physical cargo/transfer compatibility. Historical Character 1 rig approval does not approve a survivor. |
| **T09 / T14 / T32 / T33** | Resource/acquisition compatibility; persistence and receipts; current World 1 route; eventual economy reconciliation. Introducing tasks prove their own safe local outcomes first. |
| **T54 / T55 / T56 / T58** | Synchronized audio and muted cues, accessibility, task-level performance and device/lifecycle checks. |
| **T59–T61; T62 / T63 / T67–T70** | Named Characters 2–4 receive their own checks if they use this kit; later campaign/F2P/reference/device/release review integrates the feature. These tasks do not replace T23's survivor ownership. |

The current registries contain `human_survivor_attack`, but no dedicated survivor-hunting profile or meat resource row; `rescued_survivor_helper` also lacks an explicit hunt capability. **T21 must register the selected hunting/meat contract and T23 must resolve survivor capability and action-profile mappings before their affected implementation approval.** Align `RESOURCE_ACTION_REGISTRY.json`, `ACTOR_CAPABILITY_MATRIX.json`, `ANIMATION_ACTION_MATRIX.json`, the actual runtime profiles and forward task packets/checkers. A generic attack row cannot certify bow hunting. No registry is changed or silently treated as enforced by this planning update.

Preserve the exact early `T23_FREEZE_REQUIRED` survivor-profile deferral and historical T09/T16/T19 receipts. It does not waive T23's introduced survivor actions. T23 retains its original T06/T07/T14/T21 prerequisites; T21 retains its original prerequisites. Do not add a backward dependency on T23 or T31 to close an earlier non-survivor task, and do not broaden the frozen T05 asset scope. Existing owners use structured path requests if implementation needs another workstream's files.

Resolve survivor profiles for resources that are ready, introduced/covered, or required by the actual upstream tasks. Unready future fish/wheat content does not become a new backward prerequisite for T23 merely because it appears in the registry.

## Milestones and resumption

1. **Reference and kit definition:** bind current source and existing renders; select the hunting kit and explicit action/ammunition contract. This update supplies the audit and authored proposal; final kit selection is open.
2. **Tool renders and fit:** complete the selected tools' eight-angle sheets, functional details and survivor held/stowed/cargo boards; independent static-art review and repairs.
3. **Native assets and rigs:** clean meshes, appropriate character/tool controls, attachments and complete hunting clips for each introduced survivor variant; independent full-motion review and repairs.
4. **Playable hunt loop:** integrate contact, prey, meat/cargo, saves, interruption and mixed-worker behavior; verify normal-camera playback and sound, then task-level performance/accessibility.
5. **Integration and acceptance:** retest affected work on the same candidate, keep owner sign-off separate, and retain the cumulative performance replay and combined playable app after each ten completed tasks.

The [machine-readable checklist](SURVIVOR_HUNTING_TOOLS_AND_RIGGING.json) and [checkpoint](SurvivorHunting/2026-11-29/CHECKPOINT.json) retain uncompleted render, rig, animation and runtime work. The [independent review](SurvivorHunting/2026-11-29/INDEPENDENT_REVIEW.md) covers this bounded planning output only. No new rendered tool, native rig, animation, build or runtime approval is claimed by this update.
