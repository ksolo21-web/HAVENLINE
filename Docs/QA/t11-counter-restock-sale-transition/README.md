# Camp Move after an immediate restock-to-sale transition

Native headless Godot 4.7.2, PR #117 runtime `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, earlier public restock overlay `daf99cafa39636edab5a1ad5052b056afdc27185`. Fixture stages predecessor ownership and a single held meal; a real queue customer waits, a native transfer lands, and the customer's actual sale commits with one coin.

The publicly staged overlay correctly refuses movement throughout both operations but leaves the same preview disabled after the sale ends. The local candidate watches the sale/restock state transition while no pointer is held, recomputes the existing preview (without committing), and accepts a new deliberate confirmation only after the sale. Both variants retain precisely one sold meal and one coin in a cold process. Eight assertions per variant; not a device result or visual approval.

Reproduce the older behavior with `bash run.sh /path/to/imported/HavenlineLevel1` after applying the earlier overlay. The `--sale-refresh` variant requires the local candidate, held pending review. Evidence only; no changes to the active PR, production, or level data.
