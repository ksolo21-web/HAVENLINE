# Combined shelter inspection rehearsal

The existing side viewing spot, activated compact camera, and labeled shelter stages now run together in one isolated scene. For visible preview, pending, and completed shelter stages, the camera solves the player and exact authored shelter geometry against the native HUD and the actual stage card. It keeps the compact objective button visible as a composition obstacle and uses the measured safe raster for the full player and shelter envelopes. The rehearsal deliberately suppresses the unrelated native objective body; it does not exercise the expanded native details behind that button. Eligibility/cancellation hide the model; their presentation status is still verified.

The matrix uses a scripted actor start and a scripted re-entry fixture reset after cancellation. It does not demonstrate physical doorway crossing, an actual purchase, shipping availability, transaction persistence for shelter, Android accessibility, or graphics performance. The test stages use a deliberately fake, in-memory construction receipt; the native paid camp and save remain separate. The camera cost of jointly solving the phase card is not covered by the earlier single-camera warm-up benchmark.

## Run

Use Godot, the authentic starter GLB, and a marked, fresh disposable profile. Include the two source scripts under `HavenlineLevel1/tests` and start with `qa_t11_shelter_combined_visual.gd`:

```sh
p=$(mktemp -d /tmp/havenline-l1-v3-combined-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
export XDG_CONFIG_HOME="$p/xdg/config" XDG_CACHE_HOME="$p/xdg/cache" XDG_DATA_HOME="$p/xdg/data"
godot4 --headless --fixed-fps 60 --path HavenlineLevel1 \
  --script res://tests/qa_t11_shelter_combined_visual.gd -- \
  "--l1-disposable-profile=$p" "--t11-shelter-asset=/absolute/path/to/authored.glb" \
  --t11-cue-layout-matrix
```

Repeat in a fresh profile adding `--t11-cues-inner --t11-cues-large-ui --t11-cues-reduced-muted` for the Fold-style Inner Large layout. For displayed renderer captures, omit `--headless`, use a supported desktop, and add `--t11-capture-presentation`; resolution is 540×1260 Cover or 728×656 Inner for this harness, not a physical device. The closure never reports capture success in headless mode.

Optional `--t11-cold-paid` consumption needs a separately generated native **test** primary in the new marked disposable profile. Never copy a user save. This option skips camp purchase setup and explicit persist, verifies the pre-existing native profile SHA is unchanged after cold load, and confirms eight paid native lanes. Its headless assertions cannot establish paid-camp pixels.

Final early headless: Cover 58/58 and Inner Large/quiet 60/60, no Godot ERROR. Each visible shelter phase fits at 1× and 2× against player, shell, native HUD and stage-card envelopes. This is a geometry and semantic witness, not a rendered verdict; inspect actual screenshots separately.

## Rendered comparison and remaining blocker

[Early Inner Large 2× stages](T11-combined-early-inner-2x.jpg) were captured by the actual Godot 4.7.2 X11 Mesa llvmpipe renderer at 728×656. This unchanged-source run exited 0, passed **70/70** conditional engine/capture checks and wrote 10 PNGs. Independent review found the full roof, door, stone slab, separate player and status visible together. The foreground fence is close to the slab; this does not prove physical entry. The software Cover run wrote six frames, including a readable 2× pending stage, then exited 137. It is not a complete rendered matrix.

A native fully paid test save separately cold-reopened all eight conveyor routes. A low-raster paid render produced an actual completed-stage 2× frame at 364×328 but **failed** the joint-framing check (47/48); the roof clipped and the Objective button masked part of the facade. Its source save remained unchanged. This is evidence of the remaining failure, not an actual paid shelter purchase. The exact cold-paid headless script fits all stage geometries but returned **60/62** because the full native world snapshot and save bytes changed during the longer simulation. A source/after comparison found only ambient world-state changes (wolf, meat drops, clocks, actor pose, and event serial); stock, construction offer receipts, build order, and camp layout were unchanged. Do not treat either as a paid release pass, or describe ambient changes as a shelter debit.

Next: separate true window/lifecycle interruption from layout and runtime variation in the paid run, and rerun the independent rendered gate. Low-raster and software evidence do not establish native Fold accessibility or Android performance. Existing T10 binding, reinforced authored model and actual delivery/reveal are separate open gates.

The low-raster paid check adds this [capture-only patch](Paid-shelter-low-raster.patch) to the original script, with flags --t11-software-low-shadow --t11-cold-paid --t11-cues-inner --t11-cues-large-ui --t11-cues-reduced-muted --t11-capture-presentation. It captured only the completed 2× frame. Reproduce with a synthetic save generated by the cold receipt harness, never a live save. See [actual render receipt](Combined-shelter-render-receipt.json).
