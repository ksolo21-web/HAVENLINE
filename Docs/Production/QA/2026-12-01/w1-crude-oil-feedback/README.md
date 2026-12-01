# Crude-oil loop: sound triggers and captions

Measured on the unchanged HavenlineLevel1 gameplay tree 98452ed03810338e1c18132a50ea97e09cb99bc2, PR #117 head 2d0dc4932bfaf3694cb1fc43d467539c094297b3, Godot 4.7.2 ed1daf0bf.

Each of three runs repeats three authentic on-foot extraction trips through the east gate, carrying real drops to the storehouse and refining them. Only the prerequisite three camp purchases are staged. No crude, fuel, truck, or coal is staged. The three runs use captions + sound, captions + mute, and sound + captions off. Each uses a separate marked profile and shows exactly three refined fuel units and the same three distinct refinery receipts after a process restart.

- Each unmuted run emitted 12 matching cue starts on the action ticks: three pry, three drum drops and six deposit/fuel cues. Crude delivery and refinery completion use the **same** sound, 1.667 simulated seconds apart. The muted run emitted none.
- Extraction, crude delivery and refined-fuel completion each displayed their distinct text in a non-touch-stealing polite accessibility live region in both caption-enabled runs. Dropping a drum keeps the extraction caption, rather than issuing a second one. With captions off, no oil caption was visible.
- 45/45 assertions (three 12-check route runs and three 3-check cold reads). This proves runtime cue dispatch and live-region metadata, not recorded audio quality, perceived latency, physical screen-reader announcements or phone legibility. These are existing engine behaviors, not newly shipped effects. No runtime or PR files changed.

## Repeat

Import the pinned game with Godot 4.7.2, then use the bundled runner:

```sh
bash run.sh /absolute/path/to/HavenlineLevel1
bash run.sh /absolute/path/to/HavenlineLevel1 --feedback-muted
bash run.sh /absolute/path/to/HavenlineLevel1 --feedback-no-captions
```
