# T11 fence repair while the storehouse receives material

New regression for the proposed east-fence repair admission and commit boundary at 0724c51eef22c7cd43c5aa8af49ad39d93f8e9bc. Base game files come from exact tree 98452ed03810338e1c18132a50ea97e09cb99bc2; the existing admission and repair helpers are overlaid. Godot 4.7.2 ed1daf0bf.

Fixture buys prerequisites with native receipts and opens an actual east breach using the raid damage path. It carries 9 wood and 3 stone and obtains a repair quote for 8 wood and 3 stone. It launches one real wood mesh/receipt at the storehouse through the native carry pipeline. The harness then moves the actor to the repair position during the flight to test contention deliberately; it does not claim these two points are reachable that fast in normal play.

1. While the wood flies, admission returns **busy**. It does not reserve or debit material, change wall HP/collision, overwrite the save or cancel the transfer.
2. The native carry tick banks exactly one wood. The old confirmation becomes **stale** even though the bill and damage have not changed. The fresh confirmation has the same bill bound to the new save.
3. The exact fresh bill debits once and restores the barrier. A new process sees zero carried wood and stone, one wood on the shelf, one 8 wood + 3 stone repair debit and the restored collision.
4. The original wolf and competing save-lock negatives still pass.

14/14 desktop assertions. This is a synchronous QA seam, not new shipping UI or asynchronous repair. No native file, workflow, PR, or game balance changes. Does not establish independent visual approval or phone performance.

With the pinned game and existing helpers imported, run:

```sh
bash run.sh /path/to/staged/HavenlineLevel1
```

The guarded runner uses a fresh disposable profile and separate write and read processes.
