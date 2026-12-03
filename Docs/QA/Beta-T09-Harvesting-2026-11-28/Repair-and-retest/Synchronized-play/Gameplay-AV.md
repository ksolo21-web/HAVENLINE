# Harvest, threat and salvage with the original game mix

These three continuous clips came from separate private profiles on the same build. In each recording, Godot MovieWriter wrote gameplay-camera frames and the original stereo game output into a single interleaved AVI. The H.264/AAC viewing copies use one matching video/PCM interval. The untrimmed original WAV files match the AVI’s PCM bit for bit. The frame counts below exclude fixture setup and teardown.

The source commit is `b7d888cf57a8f2373373f2804e6f39513dfea950`. The root scene is `res://field_opening.tscn`. All 976 tracked files in the `HavenlineLevel1` Git tree matched before and after each capture. The full tree SHA is `06d0830006bdd5f32adbcc81cd53b3547fcfa35e`.

### Quarry and wolf

Three credited strikes depleted the starter quarry. The wolf bit twice and the lead’s health fell from 30 to 26. The wolf was defeated. The pack received six stone and two meat.

164 visible frames, 5.467 seconds. The left and right AAC playback channels correlate with the corresponding original PCM interval at 0.99961 and 0.99969. All 10 trace and media checks passed. [Play](Quarry/Quarry-and-wolf.mp4) · [Original untrimmed stereo](Quarry/Original-mix.wav) · [Cues on the movie clock](Quarry/Cue-timeline.json) · [Readback and file hashes](Quarry/Media-verification.json)

### Paid crew and two wolves

Two separately registered wolves shared the frame with the lead, hired worker and owned owl. Both companions and both wolf positions project into the camera for 33 samples at four-tick spacing. The owl made 1 credited hit. The worker’s reported job was survivor-work-pine. The worker had 0 warehouse deliveries in the recorded window. The player took 2 hits, and the wolves dropped 4 collected meat. Gathering added 12 stone. [Actor and job timeline](Crowd/Crowded-action-summary.json)

167 visible frames, 5.567 seconds. The left and right AAC playback channels correlate with the corresponding original PCM interval at 0.99953 and 0.99951. All 9 trace and media checks passed. [Play](Crowd/Paid-crew-and-pack.mp4) · [Original untrimmed stereo](Crowd/Original-mix.wav) · [Cues on the movie clock](Crowd/Cue-timeline.json) · [Readback and file hashes](Crowd/Media-verification.json)

### Salvage and pickup

The lead approached the salvage fixture, released the virtual stick and used the contextual pry. The production effects registry emitted 1 pry, 1 fuel-drop and 1 completed pickup cues. The pack held 1 can at the end. An earlier test kept steering after arrival and earned zero cans. This take uses an ordinary stick release at the work stance.

87 visible frames, 2.900 seconds. The left and right AAC playback channels correlate with the corresponding original PCM interval at 0.99981 and 0.99985. All 7 trace and media checks passed. [Play](Fuel/Fuel-salvage.mp4) · [Original untrimmed stereo](Fuel/Original-mix.wav) · [Cues on the movie clock](Fuel/Cue-timeline.json) · [Readback and file hashes](Fuel/Media-verification.json)

### Capture conditions

Godot 4.7.2 ran the field on X11/llvmpipe. MovieWriter selected the project’s 1280×720 canvas. Each recording contains 30 video frames per simulated second, 60 physics ticks per simulated second and 48,000 uncompressed two-channel audio sample frames per simulated second. Encoding was offline. These rates describe playback and simulation. Hardware frame rate was outside this test.

The harness stages player proximity and registered encounter actors. The crew fixture additionally stages paid camp progression and invokes the production survivor plot, rescue and owl roost transactions before releasing the actors to their normal AI. Normal virtual-stick events control the player through each recorded action. The production action director, native collision, depletion, damage, loot pickup and registered audio voices supply the results. Voice starts in the cue timeline are aligned to the game’s 30 Hz render intervals and may differ from a waveform onset within the mixer buffer.

The first quarry capture reported 14 ObjectDB instances and one retained resource during immediate fixture shutdown after the measured interval. The subsequent fixtures used the project’s audio drain before closing. The engine also logged a fuel texture UID warning and loaded its registered path. Separate `Engine.log` files preserve the actual diagnostics. The original AVIs were released after complete decode, PCM recovery, transcode verification and checksum checks. Original and playback FFprobe reports and first/last native frame previews accompany each clip.

[Download all three playbacks, original recordings, cue timelines and capture scripts](Three-native-routes.zip)
