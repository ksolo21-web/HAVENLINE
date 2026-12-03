# Level 7 direct belt policy

13/13 in Godot 4.7.2. Run `bash verify.sh /path/to/pinned-checkout/HavenlineLevel1`. Captures the [#137 candidate c7513364](https://github.com/ksolo21-web/HAVENLINE/commit/c751336490b2c848c2005e244d555f01802c66cf) logistics policy against its committed Level 7 start (the fixture has 7 meals on the public counter). The exact policy and resource-kind files are pinned; the only substitute is a progression constants shim.

Campaign with a purchased food belt accepts one accounted direct meal packet without needing the Level 9 supply belt. Food-only legacy saves still reject direct transit; with both purchases they still permit it. A legacy v8 food-only packet moves to the stored lane at the original 42% progress. The validator refuses simultaneous direct and shelf packets, and early food does not unlock the wood supply lane.

This tests authorization, accounting and the old packet migration, not geometry, motion, arrival, sound or a full-chain playthrough. The prior 8/10 suite belongs to an older revision. New gameplay proof should show actual packets originating at the cooker and landing at the counter in a fresh chain, separate from selling its preloaded stock.
