# T11 starter shelter import budget diagnostic

Use the full-resolution Meshy master as an art source, not as the default file to parse during a purchase. The exact detailed candidate was **11,640,796 bytes versus 43,582,700** for the master (73.3% less). In six alternating fresh process launches per asset, it reduced median synchronous Godot GLB ingestion from **592 ms to 249 ms** and median peak process RSS from **366,648 KiB to 136,822 KiB** on this Linux runner.

Both runs used the same `GLTFDocument` scene generation path, validated exact source digests, and produced one mesh instance. The detailed asset already preserves the master's three 2048 textures; separate visual evidence is in the [camp shelter art record](../../Design/CampShelter/2026-11-29/README.md). No new Meshy credits were used.

**Decision:** Do not run either raw GLB import from an input or purchase callback. Keep the published master, then profile a preimported scene with a deliberate load point on the candidate build before choosing the actual binding. The detailed model is the first candidate to test, not a claim that it fits every device. Compare scene load/attach, material/shader warm-up and build/reveal frame pacing on a representative device with the camp and conveyors present. Task-level device measurements remain part of T11; the final combined performance test remains after T20.

This is a **headless import-cost diagnostic only**. It does not measure VRAM, frame rate, RSS added to a running scene, Android, quality preset behavior, or final packaged scene/texture size. File cache was not cleared; fresh processes and alternating order keep the comparison reproducible without claiming cold disk I/O.

From the repository root on Linux, with Godot 4.7.2 and both registered GLBs available:

```sh
python3 tools/havenline/task11/benchmark_shelter_import.py \
  --master /path/to/registered-starter-master.glb \
  --detail Docs/Design/CampShelter/2026-11-29/Havenline-T11-Starter-Shelter-Detail.glb
```

[Raw measurements](Shelter-import-budget.json)
