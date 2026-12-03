# Independent worker C5 review, painted cuff follow-up

**Interim verdict. The first-step, equip and strike-timing repairs pass their regressions. The shafts still cut through the visible tan fur of both sleeves during work.** This is a focused forester review on SHA-256 bound in Stride-motion-source.json. The active human and survivor scripts start 60c3cd54 and 84f196be respectively, gait b2ad4629, and harvest pose d5d34140. The source character and both tool GLBs match the earlier reviewed files. The later appearance-switch compatibility change is outside this snapshot.

## Normal gameplay camera

stride-film/Worksite-normal-and-pinch.mp4 is 158 native frames at 800×450, 20 fps and 7.90 s. Its SHA-256 is 080c01dc5d51443ca61e73c7898f8c5eb1e6971b449cffabf587958e100570a4. The camera follows its normal framing and responds to two actual screen touches at 2×. The two rendered work intervals per site are continuous; the second repeat and navigation are omitted. The AI performed the labor in a prepared paid settlement. The spectator is positioned near each site; an independent replay with a parked player exercises the same six physical hits. The movie player and timestamp ledger are in stride-film/Native-playback.json. The software renderer establishes what is drawn and supplies no phone performance grade.

## Contact, motion and stance

All three axe hits landed at 0.9833 seconds into the strike; all three pick hits at 0.8500. There were zero unrestricted blade-to-source contacts on draw or working preparation. The struck source emitted one credit per swing. The 120 Hz outer-tip vertical velocity at the credited point is −0.190 m/s axe and −0.415 m/s pick. Both strokes reach the material while moving downward.

The first draw tick had zero right-wrist rotation and less than 0.001 m positional change. Both work-to-idle changes measured about 0.02 m per palm. On the first travel tick from the axe, boot bones moved 0.01084/0.00359 m. After mining the corresponding values were 0.00483/0.00383 m. At these moments the real root advanced about 0.002 m. The maximum displacement of the previous contact tread vertices was 0.0250/0.0275 m for the slight 4.14° axe-side turn, and 0.0065/0.0013 m for the straight pick-side departure. The authored idle-to-motion jump in the previous review is gone. The original route rows and world-space tread trace are in stride-actual and stride-exit.

## Material-level clipping

An independent scan of both unmodified tool meshes against **all** source-skinned worker triangles examined 273 poses for each tool (46 draw, 186 swing, 41 stow). Testing only rigid head/torso/forearm regions at high skinning weights gives zero unintended intersections. The separate scan of upper arms, head, opposite arms/hands, thighs, shins and boots was also clear for its disjoint tests. The whole-surface scan found contacts at the hand transition region. I sampled the donor's base-color texture and inspected the source mesh: tan fur sits above the brown mitten, with both a color boundary and a fur lip. The annotated source comparison Forester-palm-detail.jpg marks actual struck faces.

For both tools and both hands, the shaft crosses light-fur cuff faces in all 186 working poses. Right cuff contact is present throughout draw/stow. Example axe case 178 (working phase .715), right cuff triangle 10045 intersects tool triangle 23023. Example pick case 119 (working phase .398), right cuff triangle 1170 intersects tool triangle 13037. The latter fur surface is 4.1 cm from the nearest high-confidence palm surface by the reported face-vertex comparison. The whole original skin, material segmentation, pose/face IDs and exact palm/prop-local segment intersections are in stride-allfaces.json, stride-painted-fur.json and stride-local-cuff.json. Weight-only attribution would wrongly classify this visible garment as part of the grip.

The remaining legibility issue is narrow. The brown mitten should retain shaft contact, and the tan cuff should clear the shaft throughout the sampled swing. Recheck the draw/stow and both hands on the same repaired mesh before releasing the C5 row. The links to the owner and historical camera comparisons and their scope are in Worker-reference.md.

## Per-criterion worker review

The narrow scoring below applies only to the documented default forester harvesting, including the two job changes. An exact 10 is required on every applicable C5 criterion. The full T09 character set, lead orbit, pry, alternate companion, missed/cancelled jobs, hardware and later appearance-switch change have no new grade here.

| C5 criterion | Score | Basis |
|---|---:|---|
| Full cycle | 10/10 | The full first draw, working strike and withdrawal are visible against both sources. The third strike/stow and physical rewards are traceable. |
| Foot contact | 10/10 | Both boots plant for work, and the spikes in the first actual travel step seen on the prior candidate are gone. |
| Lower-body mechanics | 10/10 | Both leg chains and boot silhouettes remain separated during the job. Turn and departure measurements agree with the normal route. |
| Upper-body mechanics | 9/10 | Both hands control and retain the physical shafts, and both reach the correct target on the downstroke. The shaft also cuts into the fur immediately proximal to those grips. |
| Weight transfer | 10/10 | The pelvis lowers into delivery as the upper body turns into the strike; the two grounded boots support the motion. The measured edge travels downward at each actual hit. |
| Transitions | 10/10 | The prior popped wrists, arm translations and boots no longer jump across draw, stow and job departure. The color-material clipping is graded separately below. |
| Clipping | 8/10 | Both working shafts coincide with visibly distinct fur collar faces on both sleeves. This persists across every measured working pose rather than only at one moment of intended hand contact. |
| Secondary motion/contact | 8.5/10 | Contact credits and tool-head timing pass. The collar lip intersects the shaft instead of remaining clear outside the brown mitten. |

**Lowest observed score 8/10. Worker C5 fails on this inspected snapshot.** A corrected cuff requires a new source binding and review. No additional mandatory worker defect was observed.

The six-angle sequence is in stride-six/Six-angles.mp4, SHA-256 39dcb11d9572740ed1a52a1aad95f947facf8c35aae73870cbc64a2fcf17c91f. All 73 frames decoded, 768×448 at 15 fps (4.87 s). Each frame shows the same simulation update rendered from front, back, both sides and both three-quarter angles. Axe draw and the first complete strike occupy frames 0–29; axe stow is 30–36. Pick draw and the first complete strike occupy 37–65; pick stow is 66–72. Cuts skip the intervening travel and repeated swings. The separate native normal/pinch file retains both full first and third swings.
