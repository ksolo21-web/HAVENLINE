# T09 harvesting and automatic acquisition

The review candidate `92ec3d605566b8d4575f4eeaa207475d259cdf99` starts from the T08 review head `42889e40ee5e445e94dfbcddb77d2765a86a1e13`. The gameplay project is HavenlineLevel1 and its normal scene is res://field_opening.tscn. All 855 supplied project blobs match the frozen candidate. Builder /root and independent reviewer /root/capture. The live source selector, main, planning PR 109 and selected renders were checked before work.

## Runtime changes and measured results

- Accepted lead impacts send effects and sound to the swept surface rather than the donor pivot. Exact contact tests landed three hits for each of the five natural source families. The standard lead uses the current orbiting axe, and the forester uses the existing two-handed axe and pick.
- A save during the third hit’s fall retains the accepted stroke and fall progress. A cold restart at .30 s resumed in place and issued one three-bundle yield. The same test passed when the tree registered only after its chunk loaded. Earlier saves still load through the existing state format.
- First timber claims and recurring worker pickups remove the ground mesh after a successful save. Both losing-writer cases kept the same item and old ownership. Successful pickups remained single on disk and reopened with the correct worker custody.
- The player sees an individual arrival from each loose bundle when the flight pool has room. The live quarry shows all six paths. Dense and concurrent collection tests retained exact amounts within the existing finite effect pool.
- The first worker movie exposed that the cutaway almost hid the actual trunk. The final shader variant keeps bark visible on the selected work tree and uses the original canopy fade. Paired clips use the same source and camera orientation.

The existing authored values measured in isolated physics loops are three bundles from timber, six stone, seven slate, eight metal ore and nine coal. One physical bundle represents ten units in the HUD. The five donors remained unavailable through 4.99 played seconds and returned at five. Cold reads preserved the exact acquired quantities. The lead film stages a tree and a quarry in two snowfield locations and then uses normal touch steering. The worker film records full local work intervals from autonomous jobs with a parked player and tracks the work area using the gameplay camera orientation. Cuts and timings are documented in the fixtures. The recordings are software-rendered at 640×400 and 30 fps. Normal and two-pointer pinch frames accompany the lead clip. The interruption clip renders the third cut, a cold restart from .30 s into the same fall, and the visible end of regrowth. It omits the idle part of the five-second timer and records its 300 simulation ticks separately.

All 95 simulated accessibility checks passed. The fixture that tests east gate movement missed one inward approach in the first regression run. Both independently isolated baseline and candidate repeats passed. The fence-sweep and lifecycle suites used the repository bodies with native isolated profiles. The consolidated performance test remains scheduled after T10.

## Open approval scope

The current economic design uses mined coal as a fuel input. The historical T09 packet separately requires a liquid fuel salvage donor, pry action and typed fuel destination. The active Level 1 inventory has no distinct fuel ID or authored salvage route. The historical approval used a different game project. This candidate proves the live natural sources and preserves the distinct fuel-salvage requirement as open.

Current review uses the strict per-dimension gates. Read the [independent verdict](Worksite-review.md), [reference bindings](Reference-screen.md), and [verification record](Verification.json).
