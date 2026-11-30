# C4 exact-source review and pixel readback

## Independent verdict

The canonical specialist completed the full response for game `e5c35e7016299fb186a90b8b63fde63acfd25a30` at 23:48:19 UTC. Coverage was complete and confidence high. C4 failed its exact 10.0 criterion. The raw output is preserved unchanged at SHA-256 `729a528c28f182c4fbcf3952dc71e47c26854b39d8f44111e285d067942c111c`. [Actual critic record](C4-specialist/critic-record.json) · [Canonical validator](C4-harness.json)

| Mandatory dimension | Original score |
| --- | ---: |
| Interactable clarity | 8.5 |
| Danger clarity | 8.0 |
| Collection feedback | 9.5 |
| Resource destination | 9.5 |
| World change clarity | 9.5 |
| Next action clarity | 9.5 |

The original reviewer identified two visual issues. It judged the wolf low-contrast and difficult to identify before text appears. It considered the attack warning text-dependent and named a lack of a local high-contrast indicator. Its recorded observations otherwise describe the pickup as strong, destination clear and world change excellent. Those observations do not allow raising any score.

## Source pixel observations

Actual frame 112 shows a living wolf in a preparatory attack phase beside a clear torso silhouette and its current HP bar. Wolf attacking, Defending and the dedicated compass lane are all visible. Representative interior fur versus nearby unaffected snow has median linear-sRGB luminance contrast 11.939:1 in the original frame. At actual contact in frame 188 the wolf overlaps the player by game position and the normal full-screen red damage tint lowers the same type of sampled separation to 3.918:1. The hurt cue includes a −4 chip and track change from 30 to 26 HP. These values describe manually documented native regions, with no judgment of the entire target silhouette made from a patch measurement. [Measured pixel regions and exact hashes](C4-wolf-render-luminance.json) · [Exact prepared attack frame](../Evidence/south/Live-originals/00112.jpg) · [Exact contact frame](../Evidence/south/Live-originals/00188.jpg)

The full-screen effect is actually present in the original screenshot supplied to C4. The code drives alpha .33 on ordinary damage and zero in Reduced Motion. The pre-hit target itself has an ordinary health strip and no distinct localized shape to denote the committed windup. A compact non-color cue tied to the existing strip can add that direct target feedback before the general injury flash and preserve it in Reduced Motion. [Exact runtime damage code](https://github.com/ksolo21-web/HAVENLINE/blob/e5c35e7016299fb186a90b8b63fde63acfd25a30/HavenlineLevel1/field_opening.gd#L709-L727)

The locked Reference B scene at 00:28 uses a compact, bright green world-space bar with dark backing beside a pale hostile at the perimeter. The canonical B 00:16–24 timeline documents large pale hostiles with overhead health bars, external attacks, and damage/contact feedback. The inspected original raster does not establish a distinct glyph, bloom, shake or exact pre-hit timing. A local signal in the existing strip is therefore an accessibility adaptation within that scope. [Exact selected B frame](../Evidence/B-028.00.png) · [Locked video observations](https://github.com/ksolo21-web/HAVENLINE/blob/b80c61f13ba31bb0940792dd47976a8e2878dbf5/Docs/Design/ReferenceVideoLock/REFERENCE_VIDEO_LOCK.md)

The new matched pickup, partial and settled delivery, and actor-specific control observations remain independently verified in the native data. C4 remains failed for this exact reviewed candidate. Later changes require their own bound result.
