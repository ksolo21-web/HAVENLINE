# T09 independent harvesting review

**Verdict: changes required for the worker’s tree strike.** The player’s wood and quarry sequences read clearly. The worker’s quarry contact also reads. In the worker’s chopping sequence, the axe sweeps through pale snow where the viewer needs to see the worked trunk. At frame 19 the helper stands near x312 and the axe extends near x336. The easily identifiable dark pine is farther right, near x390. This persists through frames 0–49 of the 640×400 recording. A correct simulation hit cannot establish a visible meeting of edge and bark.

## Source and comparison

Runtime 978d8f13a25a7f226c22629398db8cc8906c748b, scene res://field_opening.tscn, tree 2804791476b72aefbcc6a5330326a0ecb52618a0. I checked the 855 active source files against their Git blobs with zero mismatches. The sparse checkout omits 101 historical entries. Sources.json and T09-initial-reference-screen.md beside this report identify the owner sheets and actual clip windows, including RF03 (A 0–5 s), RF08 (B 18–28 s), RF12 (B 16–24 and 32–40 s) and RF13 (B 10–16 and 28–40 s). I inspected the reference pixels, the candidate recordings and supporting traces. The recordings and technical fixtures were made by the implementation team.

## Native playback

Files are under /run/lock/havenline-beta-t08/closure. Both movies decode to their final frame at 640×400, 30 fps, with no audio stream. Frame indices below are zero-based.

| Movie | Observations |
|---|---|
| recording-t09-lead/survivor-and-counter.mp4, 202 frames, SHA256 e2cd279794d993ddbb52c13be399b447d4914f987ded5496e02750e5343f9ad5 | Native touch and mesh sweeps on an open-snow staging area. Three wood contacts at 0.683, 1.567 and 2.467 simulation seconds. The crown visibly falls around frames 74–96, drops appear around 97, and the wood count updates. The camera cuts to the quarry around 116. Quarry contacts at 4.417, 5.300 and 6.200 simulation seconds lead to a cracked face and six distinct stone pickup paths. HUD reads 30 wood and 60 stone at the end, consistent with ten display units per bundle. Actor and targets are positioned between examples. |
| recording-t09-worker/survivor-and-counter.mp4, 99 frames, SHA256 0ad28a0b5dd27e1d9292d5c36a695aa10ffd446985efe16237387d713c530683 | Autonomous worker, parked player, prepared settlement. Two continuous excerpts with navigation omitted. Frames 0–49 show a two-handed swing with an unreadable tree at the contact point. Frames 50–98 show a visible quarry face, pick motion and crack. The worker log records three wood contacts and one quarry contact across its longer simulation. |

## Regressions and remaining acceptance gates

* The cold-fall reproducer saved the tree 0.3 s into its fall. The prior version failed three assertions. The revised version passed all 12 including restoration to the falling state and exactly one final yield. Busy-worker save/reopen tests also recover loose cargo once. The corrected lead film and trace show three separate wood paths and six separate stone paths under the flight cap.
* The five-type geometry fixture passes 41 checks. Three accepted contacts release wood 3, stone 6, slate 7, metal ore 8 and coal 9. Tool/face coordinates, yield and a 4.99 s + 0.01 s recovery boundary are exercised. One- and ten-head controls test closed fence/gate rejection plus open gate and exterior hits. These technical fixtures move the actor between samples and advance the recovery clock. They establish physical/ledger behavior; a viewer cannot see complete regrowth or all five material responses in these two clips.
* C2 visible contact and C4 target readability remain open for worker chopping. The two-handed swing is visible, but C5’s exact tool-to-target relation cannot be signed off there. Player tree and quarry contacts have positive evidence. C3 has strong fixture support for technical custody and recovery; an exact full-lane grade is withheld. The zoom stills occur after the demonstrated contact, and neither film establishes audible impact or full five-kind recovery playback. C6 performance is deferred until after T10. No exact-10 grade issued.
* Reproduce the worker shot at the same pose, angle and distance with the active trunk’s cutting band kept visible. Compare the normal game camera before/after while preserving existing canopy occlusion. The sightline shader can reduce foliage/bark opacity to ~0.022. This is a plausible cause, not a proven diagnosis; the capture also explicitly refocuses the camera on the worker. Preserve the initial failed movie.
* The older T09 matrix at 4bce3d6f asks for separate liquid-fuel salvage. Forward CD13 selects mined coal as a fuel input. PROGRESSION_ECONOMY_GAPS.json calls coal a distinct raw input with ore for steel, and calls liquid fuel distinct salvage when a source is available. The coal fixture demonstrates nine mined coal bundles. A liquid fuel can, pry action, and salvage recovery are unverified. Keep that earlier requirement separately tracked pending authority on timing.

No game source or saves were modified by this review.
