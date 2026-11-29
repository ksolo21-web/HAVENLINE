# T11 actual camera inspection rehearsal

The opt-in scene test now drives the real field camera rather than only solving a possible camera position. It uses the exact authored shelter in the late paid camp with all eight native conveyor routes. The test places the player at a reachable starting point, then sends normal field touch drags or keyboard events for the short approach, departure, and repeat entry routes. It does not simulate a full walk from a gate or install a feature in the ordinary gameplay scene.

- **69/69** on Godot 4.7.2 headless, independently repeated on the exact source. On all four emulated Fold7 raster/UI combinations, the applied 2× camera cleared both actor and shelter envelopes and the modeled painted HUD areas. The same input path leaves inspection and leaves the original player zoom in place.
- Expanding the full objective on the inner screen returns to ordinary view instead of pretending both subjects are still framed. Collapsing it restores the fit. Pause / resize cancels input and the view; the player must move clear before re-entering.
- The experiment caches projected shelter bounds for an unchanged camera basis and asset transform. Each route built that cache once; this is a count, not a latency or device performance result. The current framing transition snaps and has not passed an independent motion review.
- The test neither creates nor funds an offer. The [receipt](Live-inspection-receipt.json) measures actual camera state and projected geometry, not the visibility of final pixels or Android accessibility.

Reference B 00:28–00:40 supports keeping gate, work and traffic context readable; it does not prescribe this focus control or camera path.

From the repository root with the Level 1 import cache ready:

```sh
profile=$(mktemp -d /tmp/havenline-l1-v3-inspection-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
export XDG_CONFIG_HOME="$profile/xdg" XDG_CACHE_HOME="$profile/xdg" XDG_DATA_HOME="$profile/xdg"
godot4 --headless --fixed-fps 60 --path HavenlineLevel1 \
  --script res://tests/qa_t11_live_shelter_inspection.gd -- \
  "--l1-disposable-profile=$profile"
```

On a capable renderer, omit `--headless` and add `--t11-capture-live-inspection` to record normal/2× compact view, expanded fallback and ordinary view after exit under the same disposable profile. Restore, focus loss and exact-balance checks remain separate from any visual rating. The feature is not enabled in the shipped game.
