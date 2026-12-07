# Guardian dog (v4f)

`res://assets/pets/guardian_dog.glb` is the rigged and animated Guardian Dog for Forge to import. When the project root is `HavenlineLevel1/`, this is `res://assets/pets/guardian_dog.glb`. Forge committed the generated `guardian_dog.glb.import`. The embedded textures are extracted on import and are not committed, like the other Meshy GLBs.

## Provenance
- Mesh: Meshy image-to-3D task `01a25099-a358-7475-bc06-446bebcd93fe` (v4). The earlier v3 mesh was task `01a2505f`.
- Credits: 60 Meshy credits in total for v3 and v4. Rigging and animation cost 0 credits because they were hand-keyed in Blender (33-bone armature, procedural keys with hind-leg IK, baked to the clips below).
- This file is version v4f: the v4e polish plus about 6–7 mm of natural hind-knee splay on the run tuck. Walk, idle and bite are identical to v4e.

## Clips
| Clip | Length | Loops | Notes |
|---|---|---|---|
| `run_loop` | 0.433 s (13 frames at 30 fps) | yes | In place. Authored for 5.0 m/s. Planted paws are locked with no slip. |
| `walk_loop` | 0.800 s | yes | In place. Authored for 0.75 m/s. |
| `idle_loop` | 6.000 s | yes | Standing idle. |
| `bite_lunge` | 1.333 s | no | One-shot lunge and bite. |

Godot 4.7.2 imports all four as animations on one `AnimationPlayer`. The importer strips the `_loop` suffix and sets linear looping from it, so the imported names are `run`, `walk`, `idle` (looping) and `bite_lunge` (no loop). `guardian_dog_motion.gd` drives them from the dog's actual ground speed.

## Specs
- Size: 1.45 m nose to tail.
- Rig: 33 bones, one skin, 5 surfaces.
- Triangles: 18,554.
- Textures: 1024². The three maps (base color JPEG, metallic-roughness PNG, normal PNG) were Lanczos-downscaled from the original 2048² maps. Mesh, rig and clips are unchanged. At the game camera this is indistinguishable from 2K; VRAM is about one quarter (16 MiB vs 64 MiB as uncompressed RGBA8 with mipmaps, or about 4 MiB vs 16 MiB if Godot uses BC7-style compression).
- The run is in place. **Set the in-game run speed to 5.0 m/s** so the paws plant without sliding. The walk is authored for 0.75 m/s.
