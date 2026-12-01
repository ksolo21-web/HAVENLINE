# A second touch on Build must not move the player

Candidate patch plus regression for PR #117 head 2d0dc4932bfaf3694cb1fc43d467539c094297b3, game tree 98452ed03810338e1c18132a50ea97e09cb99bc2. Godot 4.7.2 ed1daf0bf. This is an emulated viewport check, not a physical Fold7 sign-off.

The first finger holds Build while a second starts and drags on the visible Reinforce storehouse command. The pack contains enough to fund that command. The original dock returns false for a second index while the first owns it, so movement and the game camera both accept that second contact. The actor moves roughly 0.18 m in eight fixed ticks on either layout. No purchase or zoom change was observed.

The candidate consumes additional contacts that begin on the dock or sheet until release/cancel, even if the primary finger lifts first. Contacts beginning outside the dock still follow the ordinary input path. The dock and Field lifecycle clear ignored contacts on pause, focus loss, and viewport resizing. On the emulated 360×840 cover and 720×840 inner layouts, the same drag moves the avatar 0.00 m, changes no stock or zoom, and a new ground press can immediately reuse that finger ID after the resize. The existing pinch and Camp Move controls still pass their existing suites.

- 11 baseline observations, 22 candidate checks, 9 existing touch-resume checks and 20 existing camp-controls checks. The existing touch-resume suite logs ObjectDB cleanup warnings on both the original and candidate; no new error in the focused comparisons.
- Only two candidate files are involved. `candidate.patch` was verified against the original tree; it is stored alongside the evidence and **not applied to the PR or any live build**. No device, accessibility reader, or visual pass is claimed.

```sh
# Work only in a disposable checkout of the pinned engine (import assets first).
bash /path/to/evidence/run.sh "$PWD/HavenlineLevel1"
git apply --check /path/to/evidence/candidate.patch
git apply /path/to/evidence/candidate.patch
bash /path/to/evidence/run.sh "$PWD/HavenlineLevel1" --expect-fixed
```
