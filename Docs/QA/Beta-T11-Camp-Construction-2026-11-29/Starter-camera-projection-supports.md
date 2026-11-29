# T11 opt-in: baked starter shelter projection supports

For an orthographic camera, projecting a finite set through a fixed linear transform and then taking its min and max is equivalent to projecting its convex hull. The authored starter's source-verified GLB imported 83,571 float32 positions. The offline bake produced a 326-point convex hull of those actual **Godot-imported** coordinates, not the raw GLB accessor. An offline float64 check over all original positions and every hull plane found a maximum outward residual of 4.44e−16. Four of the imported points directly define the exact active camera/mesh basis extrema.

The QA decorator uses four points when those linear bases match exactly, the hull when the verified starter uses other finite affine transforms, and the original full-vertex traversal when the bound asset is different or invalidated. Translation is applied when casting each retained point. The cache requires exact basis and pose plus live mesh instance identity. Resource change notifications invalidate it; a notification on the bound starter also revokes the baked binding. A test-only box exercises replacement at a fixed pose and the current-cache change route, not a reinforced shelter asset. The binding's caller must pass the Mesh instance from the loader that just verified the source GLB, not an arbitrary object and digest string.

- Authored GLB SHA-256: `78e8483453aabff0a2321a85bf27c00106268133cbc82642f993fb0259c17151`.
- Godot-imported position stream SHA-256: `2215bae6853b7561ae330c2639c6d52a644ca6175d40913b45f10b795e90f830`.
- Runtime manifest SHA-256: `9668f2712d6c4d3b3e77b6335eb012172885fce6c176dafed54452a0c1f6ce0a`.
- Verified projection comparisons use the 83,571-point original Godot traversal as the oracle; geometry is not a substitute for software-rendered or mobile evidence.

## Reproduce

Use an existing project import cache, the exact authored GLB, Godot 4.7.2.stable, and a marked disposable profile:

```sh
p=$(mktemp -d /tmp/havenline-l1-v3-extents-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
export XDG_CONFIG_HOME="$p/xdg" XDG_CACHE_HOME="$p/xdg" XDG_DATA_HOME="$p/xdg"
root="$PWD/HavenlineLevel1"
asset="$PWD/Docs/Design/CampShelter/2026-11-29/Havenline-T11-Starter-Shelter-Detail.glb"
godot4 --headless --fixed-fps 60 --path "$root" \
  --script res://tests/qa_t11_baked_shelter_projection.gd -- \
  "--l1-disposable-profile=$p" "--t11-shelter-asset=$asset"
```

For offline authoring use fresh profiles as needed. The separate tests `qa_t11_bake_projection_supports.gd` (full scene) prints the `T11_PROJECTION_SUPPORTS` JSON for the four fixed points, and `qa_t11_export_projection_vertices.gd` (no scene) writes `starter-imported-vertices.f32` inside the profile. Pass these two outputs and the exact authored GLB to `bake_t11_starter_hull.py` (NumPy/SciPy); compare regenerated SHA before updating the test manifest.

No production camera, asset, purchase authority, price, stage, save schema, accessibility verdict, or device frame-rate claim is changed.

## Fresh-engine result

**85/85 headless checks passed**, including all four original 2× interactive control/raster cases, each using four support points exactly once with no full-surface walk. The isolated oracle checks report unchanged-pose mesh swap, in-place witness resize and starter mutation notification all invalidating safely. Arbitrary tested translations, alternate camera basis, and alternate mesh scale match the independent full-vertex projection within 0.00001 projection-space units. One narrow first projection sample on the current host measured 12 µs for the supports versus 24,943 µs for the full-surface oracle; this is neither a latency distribution nor a native-build/real-device frame-time measurement. The offline generator also reproduced the manifest byte for byte.
