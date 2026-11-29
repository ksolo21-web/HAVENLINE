# Full-size Inner HUD: shelter phase stills
Three independent cold X11 runs of the same fully paid conveyor-camp fixture. Each run rendered one state at 2× inspection zoom with large UI, reduced motion, and muted audio. Preview and pending are an unpriced rehearsal on top of the paid **conveyor** camp, not real shelter purchases.

- The native 2D window and resulting PNGs were 2184 × 1968. The 720 × 720 stretch base expanded to a logical viewport of about 694.78 × 626.09. The room is a simulated Inner layout, not a Fold device.
- Godot used GL Compatibility on Mesa llvmpipe. The test set 3D scale to 1/6 immediately before draw, after the game had set it to 1.0. The selected shadow-atlas override also applies. Previous low-window evidence had 91.62-unit touch heights. The larger HUD no longer needs those enlarged minimums. These are recorded geometry and settings, not a measured GPU resolution or physical-device performance claim. [Godot 3D resolution scaling](https://docs.godotengine.org/en/stable/tutorials/3d/resolution_scaling.html)
- Every run reopened eight conveyor routes, checked the control and camera masks, and left the generated fixture save byte-identical. The machine receipt lists all checks and source frame digests.
- Independent visual review: 9.5/10 for scoped still readability. Roof, doorway/step, and player are visible. All three states are readable without relying on color. The low-raster 3D output is visibly soft and is not evidence for the visual fidelity or motion gates.

![Preview, pending, and completed shelter states](T11-paid-inner-phases.jpg)

[Machine receipt](Paid-inner-phase-receipt.json) · [Reproduction runner](run-paid-inner-shelter-raster.sh)

Use the generated synthetic fixture only; the runner rejects any other save. These stills do not verify live purchase, camera transition, actual Objective disclosure in the combined view, persistent danger, construction sound/motion, reinforced assets, or hardware accessibility/performance.
