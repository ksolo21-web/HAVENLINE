# Independent acceptance audit — Havenline W1 art brief and first concept batch

Reviewer: `/root/independent_critic`; date: 2026-12-04. This is a source/requirements audit before the candidate exists, not a release approval. User attachment is the acceptance authority. Source snapshots are pinned by the parent to main `c7749caf08782ef60b9bf2b00eb3a3816e540236`, PR149 `36d0c040d623e6c9678aa22eede4b1bef01d4d99`, and PR152 `0996d605763f641b5927096fad6f8841f78974df`.

## Mandatory acceptance ledger

| ID | Requirement | Required evidence | Initial state |
|---|---|---|---|
| S01 | Read five named GitHub documents at current pinned versions | Source texts, exact SHA and URL ledger | Source texts available; parent must retain exact pins |
| S02 | Inspect C1–C4 turnaround images in the named attempts folder | Actual images inspected, selected filenames and version authority recorded | Not yet provided to critic |
| S03 | Reconcile newer source rulings with historical sections | Explicit source precedence and conflict notes | Findings below |
| D01 | One Markdown document, summary table first, Part A then Part B, short open questions at end | Actual final Markdown and full-table/content crosswalk | Not yet supplied |
| D02 | Summary has asset name, level, type, build priority | Every brief has corresponding row and stable name | Not yet supplied |
| A01 | C2, C3, C4 and playable Midnight Man | Four complete character entries | Not yet supplied |
| A02 | Every character: role/personality, silhouette, hex palette, outfit layers/materials, face/hair, phone/top-view readability | Field audit of all four entries | Not yet supplied |
| A03 | Every character: standard humanoid rig plus appropriate secondary bones | Four rig notes and clear asset-vs-game pose distinction | Not yet supplied |
| A04 | Every character: relaxed-arms idle, walk, run, carry, chop, mine, build, repair, attack, hurt, celebrate | Complete eleven-clip list for each, or unambiguous shared list explicitly inherited | Not yet supplied |
| A05 | Ready-to-paste Meshy positive and negative prompts | Each prompt self-contained enough to preserve constraints | Not yet supplied |
| B01 | Complete L11–50 content coverage including upgrades | 44 current crosswalk IDs reconciled with legacy 42 Loom entries | Count verified; candidate pending |
| B02 | Supplemental requested models/props/resources | Pump, refinery, resin taps/buckets, resin, latex, rubber, steel, reinforced-frame item; required icon set | Not yet supplied |
| B03 | Per asset first level, purpose, metric footprint, states, materials, positive/negative prompt, icon brief | Per-entry field check; unavailable facts marked TBD and surfaced in open questions | Not yet supplied |
| B04 | No invented mechanics, unlocks, coordinates, states or tiers | Claim-to-source review; visual proposals explicitly labelled as art direction | Not yet supplied |
| B05 | PR152 scope integration | Dog/required rig kit/portraits considered explicitly; excluded broader systems not silently turned into new gameplay | Not yet supplied |
| V01 | Grounded polished stylized PBR; matches C1/camp; no low-poly/placeholder result | Actual generated sheets plus source views | Not yet supplied |
| V02 | First few assets follow priority order | Generation receipt list vs PR152 batch order | First batch must start smokehouse, woodshed, crew cabin, then pump/refinery |
| V03 | Four cardinal views per generated 3D asset | Front/back/left/right actual image panels | Not yet supplied |
| V04 | Uniform scale and camera height; orthographic-style no perspective | Pixel inspection, roof/side alignment, consistent parts and dimensions across views | Not yet supplied |
| V05 | Plain light-gray, even soft light, no cast shadows, whole object, no clutter/watermark/text on object | Full-sheet and detail review | Not yet supplied |
| V06 | Same geometry/detail identity across views | Occlusion-aware detail correspondence checks; defects cannot be averaged away | Not yet supplied |
| V07 | Exact asset/view labels | Filenames or external panel labels/captions; no lettering on asset surfaces | Not yet supplied |
| V08 | Characters palms DOWN, straight horizontal arms, spread fingers, slight leg separation, neutral expression, empty hands | Actual character sheets when that batch is generated | Deferred if first batch contains no characters |
| V09 | Character clothing/hair clears armpits and arms | Full body plus detail crops when character images are generated | Deferred if first batch contains no characters |
| V10 | Icons square/flat background/one consistent style | Actual generated icon images for included icon batch | Deferred unless this batch includes icons |
| H01 | Resumable queue/checkpoint and honest delivery status | Exact next asset; prompt/source/defect history; completed vs queued count | Not yet supplied |
| H02 | Independent critique, fix and retest | This agent's report on actual candidates, recorded revision/hash | Pending |

## Source conflicts that materially affect the brief

### 1. Rubber Option A is chosen; PR body is stale

`sources/rubber.md` starts with **Option A with the split cure: CHOSEN design**. Section 0 records Kaleb's decision on 2026-12-03 at 11:01 PM ET. The chosen chain is resin taps → crude + resin blended at refinery → latex → smokehouse rack curing. It is design-only, to build after the test build, and has not been applied to the published main JSON. Do not present A/B/C as unresolved alternatives merely because the PR remains a draft or its body is older.

Required distinctions: 6.0 s visible cure; 0.75 s hands-on; 5.25 s in-session background; no offline rubber/resin/latex production; paused cure resumes after session return. Tap kit is included in L26 `greenhouse_beds_2` with no additional bundles. Three resin pines, taps at 1.0–1.2 m; pine target about 5.0 m (4.8–5.5 m) is source-stated, not invented. Only tap hardware can be damaged, never the pines. Cracked bucket/resin drip is specified. Unbroken damage retains resin; broken bucket loses at most its one bundle. Refinery has no coal input. Current main's fuel|rubber switch is replaced by fuel|latex in this chosen design.

### 2. Current crosswalk lists 44 content IDs

A parser counted 44 names in the current `levels.md` table, including L27 `snow_garage` and `snow_truck`. The 42-entry prose describes the Loom additions before these two named purchases were added. The brief must cover 42 + 2 and state the distinction rather than repeating an inaccurate total.

### 3. Character references conflict on equipment and hand pose

The 2026-11-24 style source preserves C2's raised hood and blue bedroll, C3's open coat/cream vest/tall framed pack, C4's harness/brown bedroll. PR152 §6 points to a newer frozen reference set at 1.90 m **with no backpacks**. Recover that freeze before choosing the current equipment. Keep old identity evidence and rendering style without silently reintroducing retired packs.

The user attachment explicitly says palms face **down**; the historical style source says palms face **forward**. The current user instruction controls. Document the override so prompts cannot accidentally inherit forward palms.

### 4. New buildings rarely have approved metric dimensions

The five named source snapshots do not establish a complete footprint schedule. A made-up precise footprint would violate “don't invent” and the existing TBD layout constraint. Use sourced dimensions where available, and explicitly distinguish TBD engineering dimensions from proposed visual shapes. A concept sheet cannot verify physical meters or collision/rig readiness. Do not call all assets final production-ready while required dimensions remain unresolved.

### 5. Truck ramp is not a documented mesh tier ladder

Economy §5 says one truck's gather rate rises by level at L28–33, with no running fuel cost. This does not authorize six invented physical upgrade tiers. Document existing truck/garage states and note unspecified visual tier changes as open. Garage is not a raid site. The truck is purchasable L27 and gathering effects start L28. No truck dock.

### 6. Separate tower combat ladder from visual tiers

`tower_tier_2/3/4/5_fittings` at L15/25/35/45 are ladder fittings. Separately named tower visual tiers at L20/30/40 and gate visual tiers at L18/28/38/48 have no new combat effects. Distinct apparent construction is fine as art direction; stats or new attacks cannot be invented. No forge, metal bench, separate material counter, survivor 7, or post-L50 escalation.

### 7. PR152 widened art scope without assigning all levels

Dog and owl remain W1; gray wolf, fox, lion, tiger and bear companions move later. Dog optional unlock level and fishing placement remain unset. Briar Vale is an open ruling, not approved W1. The art brief should carry required dog/portrait/socket/clip work as clearly separated supplemental production obligations, not assign unprovided levels or confuse hostile wolves with the excluded companion wolf.

## Image review approach

I will review the actual generated four-view sheets. Natural occlusion in opposed orthographic profiles is acceptable; duplicated, detached, mirrored asymmetric details, changed geometry, or invented hidden views are failures. Orthographic still concepts are suitable to review concept consistency; they cannot certify the Meshy output mesh, exact scale, topology, UVs, PBR maps, bone weights, motion, runtime fit, or device performance.

For buildings, the user requests no text on the art yet asks for labels. Place exact asset/view labels in image filenames or external panel margins/captions; do not put lettering on the modeled object. Inspect any label output as delivered, not only the prompt.

## Review gate

The candidate is not scored yet. PASS requires a score strictly greater than 9.0 in every applicable mandatory dimension, every mandatory check passed with current evidence, and no open major/blocking defects. Document completion and first-batch visual completion are separate. Remaining batches are queued explicitly under the user's “next” cadence and must never be represented as already generated.

### Policy and reference follow-up

The parent recovered the repo's `reference_standard.md`, `reference_policy.json` and newer `frozen.md`. The stronger repo policy also applies: final reference-sensitive dimensions require at least 9.9 unrounded; existing C1–C5/C11 exact-10 gates stay exact-10; other mandatory specialist dimensions require at least 9.5. None of these scores may override failed or missing evidence. The user attachment's explicit 1.90 m actor requirement agrees with the newer frozen set, superseding the older policy's 1.75 m companions text.

I directly inspected all eight local source images: `references/character-{1,2,3,4}-cardinal-r2.png`, plus `references/c1-current.jpg` and `references/c{2,3,4}-current.png`. The old cardinal sheets are mature-proportion and rendering context. The current targets have compact silhouettes and mitten-like hands, but frozen.md explicitly requires tall adult proportions. The requested distinct spread digits are a current required adaptation, not permission to preserve mitten stubs. C2 current cues include down hood, side-swept bob/braided temple, silver hoops, glasses and one hip pouch. C3 has center-parted curls, burgundy throat, cream vest, shoulder strap remnants and two hip pouches. C4 has a black headband, gold hoops and laced boots. No old backpack/bedroll should reappear. The exact unseen rear construction remains authored design and must not be described as observed target evidence.
