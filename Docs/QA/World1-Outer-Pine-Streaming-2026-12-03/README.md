# World 1 outer pine streaming height witness

Target: #147 at `849de75df080e07aba6640f245ab1e60a9dae3c5`. Diagnostic only, no gameplay patch.

The [outer streamer](https://github.com/ksolo21-web/HAVENLINE/blob/849de75df080e07aba6640f245ab1e60a9dae3c5/HavenlineLevel1/world_landscape.gd#L166-L180) promotes a proxy within 5 m and demotes beyond 8 m unless it is an active worksite. Its far representation multiplies the native height by 0.69 and the row scale. Its near representation omits an explicit height at construction; the [factory](https://github.com/ksolo21-web/HAVENLINE/blob/849de75df080e07aba6640f245ab1e60a9dae3c5/HavenlineLevel1/field_opening.gd#L395-L410) uses seeded 4.60–5.40 m and then the outer streamer multiplies by the row scale.

Godot 4.7.2 loaded the three exact GLB blobs (61a6de1c, 37677fa9, 1a580709). The component witness samples every seed bucket at three row scales (0.86, 1.0, 1.16), for 909 comparisons. At scale 1, proxies measure 2.111 / 1.971 / 2.252 m. All 909 near forms are taller by 2.019–3.978 m. This proves the height mismatch in the component, not where the switch is noticeable at the standard camera. No live field or screenshot result.

Reproduce: copy the probe to an empty Godot 4.7.2 project and run `godot --headless --path . --script probe.gd -- /absolute/path/pine_1.glb /absolute/path/pine_2.glb /absolute/path/pine_3.glb`.

Acceptance: select stable IDs for all three variants along the established Level 11 coal route; check the same tree at 5.05/4.95 m on approach and 7.95/8.05 m on departure. Compare vertex bounds and normal-camera silhouette; verify the trunk hit footprint separately against baseline, and no duplicate award after harvest/regrowth. Use one visual height for near and far or preserve both original forms outside the opening grove; do not resize harvest reach with the visual height.
