# Camp Move: locate the heavy pause delay

Evidence only, following 642ce8f4a6d4b16a19d4b5a6375822cc34227239. Source is the same disposable combined overlay from e1d5c3b9796770a0f3a7b996b2a88f7182e709b2. Apply instrumentation.patch from inside that disposable game directory only (`patch -p0`). Run `bash run.sh PATH_TO_INSTRUMENTED_GAME --heavy` and `bash run.sh PATH_TO_INSTRUMENTED_GAME --heavy --fault`. Uses 60,000 synthetic wood receipts and Godot 4.7.2. Instrumentation only inserts timestamps around the existing lifecycle code in field_camp_layout.gd; it does not modify the native save engine.

| Already-submitted placement | Entire pause | Native scheduler wait | Apply save result | Apply layout/HUD |
| --- | ---: | ---: | ---: | ---: |
| Writable journal | 388.9 ms | 346.9 ms | 36.6 ms | 5.4 ms |
| Competing write lock | 100.2 ms | 59.7 ms | 40.4 ms | 0.2 ms |

37 assertions passed, including cold reopen, exact stock and build-receipt conservation, and exactly one route invalidation on success. Lock rejection kept the old model, route and journal. Since successful pause spent roughly 89% inside the native scheduler call, tuning the placement UI alone cannot address most of that delay. The locked result also makes save-result rollback/UI refresh worth measuring separately. The instrumentation does not yet disaggregate worker restore/validation, serialization, disk durability, or main-thread adoption. One sample per case on desktop, not Android timing or a percentile. No release code, workflow, or PR changes.
