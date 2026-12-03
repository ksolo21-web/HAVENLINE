# Independent T10 playground readback

The previous signed Android test is `com.kaleb.havenline.checkpoint10` 0.10.1-checkpoint, SHA-256 `7782300ef477c364b4a67a1f5f170f97620ceea166bd7a6b9d29d4de2b61193b`. Its actual runtime contains 140 compiled GDScript files. A direct byte comparison with the earlier T09 export found 106 identical scripts, 24 changed and 10 new. The prototype reconstruction recovered all 34 differences. Recompiling and decoding them reproduced 127,098 lexical tokens, all serialized literals, exact newline token positions and the exact indentation structure after mapping one-column levels to four-column tab widths.

The final desktop validation pack SHA-256 is `c78a1bce921c763fbfd1db8103be1f8dfff8f762017efa1d568e0df29f76e9e3`. The signed test app SHA-256 is `8ead2796fc968cedb28569db95a25a1f698df0354ae23bc85c30f86c18e93599`. The app contains the exact 22 compiled overrides and four derived Meshy resources tested in that desktop pack. A full entry comparison kept 1,062 original members byte-identical. The Android package manifest and compiled resource table carry its test identity. The v2 and v3 signature checks and 16KB alignment check passed. [Archive member proof](APK-final-native-match.json)

| Independent check on the final pack | Result |
| --- | --- |
| New and previous save migration | 15/15 |
| Cold new-process restore | 2/2 |
| Transformation authority, replay and partial reload | 36/36 |
| Fresh startup | Passed |
| Derived straight, corner, left corner and incline ArrayMesh | 4/4 loaded with expected hashed geometry |

I also inspected the separately captured paid-start and placement before-and-after images. The same untouched payer no longer needs to move closer after the actual survivor payment. The worker travels and applies the established axe. The actual build-pad packet visibly arrives from the printed edge and corner before the cost changes. These captures establish the specified repair behavior in those cases. [Reference bindings](Reference-bindings.md)

The signed candidate uses a separate Android application ID so the issued checkpoint can coexist with it. Cold migration above exercises the game save contract in isolated desktop profiles. Native Android installation, physical-device timing and final owner sign-off are separate.
