# Latest gameplay tree follow-up

Verified the `b21dad0b8d92e7b663b96dbd8f3ceb79d0e9a53e` gameplay tree: copied the clean 174253bd project, overlaid all three gameplay files changed by GitHub compare, and matched each blob hash against that compare. The fourth changed file was a workflow, not used. Headless Godot 4.7.2 with disposable storage, same fixture as README. Run `probe_latest.gd` using the same launch command.

- Ultra → Low → High → Low → Ultra switched exactly between 45 visible cell mesh batches and six visible merged batches, with no double-visible mode.
- All 114 mapped mesh slots agree on authored world transform and are one-to-one; no duplicate among 228 gameplay registrations. Both backdrop layouts retained shadow casting off and LOD bias 0.6.
- A/B sightline decisions still matched 74,328/74,328, 2,030 positives. Ten paired component rounds reported 109479 → 83920.5 µs median per sweep of all test cases (about 23% less time); the cache is diagnostic only.

Headless metadata and visibility checks do not verify rendered silhouettes, live hidden-slot GPU updates, normal-route frame times or Fold7 performance. PR and game source unchanged.
