# T11 cooker destruction: ingredient and finished-meal custody

Native desktop Godot 4.7.2; 60 fixed simulation ticks/s. Runtime source 461084002b78869c1d655f056ad278adc9cdf652; HavenlineLevel1 tree 98452ed03810338e1c18132a50ea97e09cb99bc2 matches PR #117 at 2d0dc493. Three independently staged copies of the existing paid-camp fixture and two native launches per copy. Raid timing is staged; the native damage, cooking, freight, pickup admission and save paths are exercised. No gameplay code or PR was changed.

1. **Finished at cooker:** the intact output apron is reachable. After destruction, the same apron refuses pickup, while the paid outgoing belt delivers that one already-made meal to the counter.
2. **Raw inbound:** one parcel already reserved before damage reaches the broken end and remains on the belt at 100% progress. It does not enter the hopper, debit the shelf again or turn into a meal.
3. **Warehouse control:** briefly closing the counter stages one real cooked meal in the warehouse using the native freight route. After reopening the counter and destroying the cooker, the stored-meal route still delivers it once. Separate raw quantities in the hopper and on the belt remain accounted for.

All three cold runs restore exact counts and retain them for six more simulated seconds without a duplicate. 27/27 witness assertions; these characterize current behavior, not a policy pass. Actual Level 1 replacement is not present here. Recommendation: preserve completed meals consistently, including for camps without belts; account for the stranded ingredient separately from the destroyed machine's elapsed work. Do not stop unrelated warehouse deliveries.

```sh
bash run.sh /path/to/imported/HavenlineLevel1
bash run.sh /path/to/imported/HavenlineLevel1 --finished
bash run.sh /path/to/imported/HavenlineLevel1 --warehouse
```
