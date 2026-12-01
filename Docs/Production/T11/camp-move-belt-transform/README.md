# Camp Move: first resumed timber transform after relocating a live saw

Evidence only, Godot 4.7.2 `ed1daf0bf`, engine candidate `cd112f33c266206a6035a2177eb1d6cf18687bdf`, 60 simulation ticks/s. The prior candidate passed conservation and cold restart. This reports a separate presentation discontinuity rather than retesting delivery counts.

The fixture uses the live supply conveyor and one native wood unit. It samples six ordinary movements of the actual displayed cargo node, moves the paid saw through Camp Move and compares the last pending-save transform to the first resumed transform. The same node stays fixed during the save. Its first step after the move is about 0.296 m versus about 0.060 m during normal travel (4.93×). The saved normalized progress is unchanged during the commit, but the first resumed frame samples it on a different route. Camera projection is recorded for follow-up, not asserted as physical handset pixels or visual approval; this is headless and does not show what is actually visible when the modal fades.

Next step: capture the transition at normal mobile camera before approving the presentation. If visibly abrupt, test holding only affected dispatch and allowing active freight to drain before the move or a short, route-aware visual handoff that never changes production and does not clip through objects. Do not alter the committed progress just to smooth the render. Neither remedy is installed here. No runtime or PR changes. An initial run emitted headless dummy-renderer mesh diagnostics, not a crash; a clean repeat (if available in the receipt) is distinguished from the measured gameplay result.

## Reproduce

Import the candidate's assets, set isolated XDG directories, and use a fresh disposable profile.

```sh
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"
godot --headless --path HavenlineLevel1 --fixed-fps 60 \
  --script "$PWD/Docs/Production/T11/camp-move-belt-transform/probe.gd" \
  -- --t11-place-write --l1-disposable-profile="$p"
```
