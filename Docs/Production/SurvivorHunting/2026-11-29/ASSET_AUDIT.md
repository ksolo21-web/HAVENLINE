# Survivor hunting: reuse and missing evidence

**Reuse the two established survivor identities and the existing Atlas Bandit Archer bow/quiver design vocabulary. Propose one starter hunting kit—bow, arrow/projectile and quiver with its mount—while treating its survivor adaptation and final approval as unfinished.** No owner-selected hunting loadout or ammunition economy was established by this audit.

## Scope and sources

Read-only audit dated November 29, 2026. Parent supplied planning base `4bce3d6f5faeb9258e26f0fc810bc85773d47d36`, gameplay `fad3af0a45e94262737077ae513827b5042adb41`, and PR110 art `d90befebc213c80162fd6025605656c395650870`. The catalog’s original image pin is `a868ae89cdf2f120b478aa0a48fff35e09cc465c`. Immutable local Git bytes and hashes were verified; this analyst does not claim a new independent remote-head check.

Fifteen relevant source sheets were actually inspected through full-sheet contacts and useful equipment/rear closeups. The bounded native source/asset inventory was inspected, including the survivor GLB structure. No source asset, repository branch or runtime was modified; no art was generated. Findings do not establish that no additional asset exists elsewhere in the archive.

## Reuse/gap table

| Candidate | Actual evidence and reusable material | Remaining work / decision |
| --- | --- | --- |
| Survivor Male 01 and Female 01 | Existing unarmed eight-angle body sheets. PR110 reuses the exact bytes with static 10/10 review. Blue/orange winter clothing, gloves, male side satchel/crossbody strap, female backpack and braids remain the character targets. | These are not bow-equipped or hunting use states. Preserve their identities; add compatible equipment views and cargo-safe contact/motion evidence. |
| Survivor pose/hand supplements | Four body cardinals in spread-arm poses, plus left/right palm/back glove detail. These remain additive references for the same identities. | Historical static 9.6–9.7 scope, not newly recertified here. Open-hand illustrations do not prove native curled grip, string contact, skinning or animation. |
| **Atlas Bandit Archer** | Physical wooden strung bow and leather quiver in isolated front/rear gear views. Four body cardinal views include the back-mounted quiver and exposed arrow fletching. This is the best existing kit design basis. | Historical pose 9.6 / hands-gear 9.5. It is an armored hostile reference, not a selected survivor loadout. Adapt scale/mount; add all eight prop headings, a complete isolated arrow including tip/nock, drawn/relaxed bow and equipped survivor use states. |
| Bow defense purchase plot | Eight perspectives of a floor purchase tile bearing a white bow/arrow icon. | Useful UI vocabulary only. It is **not** an eight-angle physical bow reference. |
| Atlas Spear Raider | Isolated front/rear spear plus armored body/hand reference. | Reserve alternative; no need to expand starter scope to a second hunting weapon. No complete prop turntable or survivor-specific use states were established. |
| Rival Rifleman | Eight actor headings and static rifle hold/aim/advance/recover poses. Turnaround reused at static 10/10 in PR110; detail sheet retains historical scope. | Reserve firearm design, not a survivor firearm decision. Held actor views obscure parts of the prop; no native survivor rifle grip/reload/recoil proof was inspected. |
| Harpoon Hunter | Eight actor headings; harpoon grip, coil/tether, ready/aim/recover stills. Turnaround reused at static 10/10 in PR110. | Reserve hostile kit. Survivor adaptation and tether/throw/retrieval mechanics would add unnecessary starter scope. |
| Current native survivor | Actual skinned male body: 1 skin, 18 joints, JOINTS_0/WEIGHTS_0. `field_human.gd` uses its Skeleton3D and procedural gait/work drivers, with axe and pickaxe. | No embedded animation clips is not “unanimated”: motion is driven separately. No finger joints are listed. Bow grip/string/arrow/quiver controls and clearance remain unproved. Female-survivor GLB was not located in the bounded settlement_people inventory. |
| Current hunting source | `field_survivor.gd` already implements approach/strike/pickup, then calls `actor.pose("chop", …)` and blade-sweep hunting contact. | Preserve useful route/contact/cargo foundations, but do not approve forestry chopping as the finished bow hunt. Add a distinct hunting action profile and its real evidence. |

## Proposed starter kit and acceptance additions

The authored proposal is one stylized hunting bow, one arrow/projectile design, and one quiver with its attachment. Use the archer reference’s warm wood, wrapped grip and stitched leather as the design basis; retain the survivors’ existing clothing and body proportions. This is a proposal, not an invented owner approval. No consumable ammunition costs, refill station, retrieval rate, new resource family or numeric balance is assumed.

The archer’s back mount cannot be copied blindly. The female survivor already has a rear backpack and braids, while the male has a satchel strap crossing the back. Freeze a reachable side/back mount and draw path after testing both identities with their actual supported cargo. Later hunt-capable variants need the same checks.

Required new evidence should cover:

- Separate physical bow/arrow/quiver views at all eight headings, plus grip/string/nock/tip/mount closeups and relaxed/drawn bow states.
- Both survivor identities equipped: stowed, ready, nock/draw, aim, release/recovery, cancel, move/turn, pickup and fully loaded return. Preserve the original neutral sheets.
- Native compatible skin/weights, attachment/socket transforms or equivalent controls, bow deformation, release ownership, hand/string contact and mounted quiver behavior. Reuse the 18-joint body where suitable; add needed controls without treating a static reference as a rig.
- Actual full cycles/transitions at normal and slow playback, with meaningful front/rear/side/three-quarter and hand/feet/gear views. Check planting, knees/toes, wrists/elbows, face/string contact, bag/cargo clearance and interrupted motion.
- Eligible prey, approach/range/line of sight, fleeing/replanning, hit/miss/cancel, simultaneous hunters, exactly-once damage/meat/pickup and save/reload under existing task gates. No new task IDs or runtime approval are granted here.

The active tool bindings are `axe-field-grip.glb` and `pickaxe-meshy.glb`, through `weapon_orbit.gd`. The separately parsed `pickaxe.glb` is an alternate asset, not the selected survivor pickaxe.

## Publication evidence files

[ASSET_AUDIT.json](ASSET_AUDIT.json) contains the structured reuse/gap table, current selected-reference scope and acceptance additions. [asset-image-bindings.json](asset-image-bindings.json), [asset-native-bindings.json](asset-native-bindings.json) and [asset-document-bindings.json](asset-document-bindings.json) retain exact commit/path/Git-blob/SHA-256 identities and pinned GitHub links. [asset-native-path-scan.json](asset-native-path-scan.json) records the bounded filename-search scope.

The fifteen original source images are already preserved in GitHub and are **not duplicated in this package**. Every original has an exact pinned GitHub URL in the image bindings. Any `local_analysis_only_path` records the historical inspection input and is not a shipped file. [asset-evidence-bindings.json](asset-evidence-bindings.json) binds the seven inspected files below to their original images and crop regions. The three intermediate rear crops are documented as local analysis only, not as included files.

This package preserves the exact bytes of the seven actual inspection images. It adds no artwork or new art/rig/runtime approval:

- [Survivor bodies](inspection/survivor-bodies.jpg)
- [Survivor pose and hand supplements](inspection/survivor-supplements.jpg)
- [Bow plot and spear references](inspection/bow-spear.jpg)
- [Rifleman and Harpoon Hunter references](inspection/ranged-hostile-tools.jpg)
- [Atlas Bandit Archer references](inspection/archer-reference.jpg)
- [Bow/quiver front and rear closeup](inspection/bow-quiver-front-rear.png)
- [Survivor bags and archer mount comparison](inspection/rear-clearance-comparison.jpg)

[ASSET_AUDIT_MANIFEST.json](ASSET_AUDIT_MANIFEST.json) lists the publication files and their exact sizes/hashes; it excludes itself.

Primary reusable references:

- [atlas-bandit-archer-pose](https://github.com/ksolo21-web/HAVENLINE/blob/a868ae89cdf2f120b478aa0a48fff35e09cc465c/Docs/Design/MissingRenderCoverage/2026-11-27/coverage-completion-01/selected/atlas-bandit-archer-pose.png); Git blob `152a478b6a6719d538edf58454d83cd8b0c4e618`; SHA-256 `d18c696d876e9871f4101f685cc90411cdffdcd830e6d9603f4cf1c3641357b2`.

- [atlas-bandit-archer-hands-gear](https://github.com/ksolo21-web/HAVENLINE/blob/a868ae89cdf2f120b478aa0a48fff35e09cc465c/Docs/Design/MissingRenderCoverage/2026-11-27/coverage-completion-01/selected/atlas-bandit-archer-hands-gear.png); Git blob `178a2df43d0b46902001af286069d1d02c118629`; SHA-256 `13598c309bf454d53f5f5a902748d779be3f4076202ff943c506463bd82466aa`.

- [survivor_male_01](https://github.com/ksolo21-web/HAVENLINE/blob/a868ae89cdf2f120b478aa0a48fff35e09cc465c/Docs/Design/RenderArchive/2026-11-23/selected/characters-survivors-npcs/survivor_male_01.png); Git blob `3759a2450bcc1a9a8c61d114abaf462bd0b7ec1b`; SHA-256 `03a84c4c781047b66f6c9f197f687010b4de52087f53027328cf8a45570cd27e`.

- [survivor_female_01](https://github.com/ksolo21-web/HAVENLINE/blob/a868ae89cdf2f120b478aa0a48fff35e09cc465c/Docs/Design/RenderArchive/2026-11-23/selected/characters-survivors-npcs/survivor_female_01.png); Git blob `017cf2e6774525361b8ec8a86baaab431020df3e`; SHA-256 `2c372b4de97428bcca3e3830e2e9de6d79fa1db3a6cbf7a142b8abd6b5a88cf1`.

Native survivor identity: `HavenlineLevel1/assets/settlement_people/survivor_male_01.glb` at `fad3af0a45e94262737077ae513827b5042adb41`; Git blob `32b4329ef7d37f03a91410b22f9d281fe3e40f55`; SHA-256 `8768255badde45f66114c5fefbada73771873558ce117b8360bf4cea96acc88c`.
