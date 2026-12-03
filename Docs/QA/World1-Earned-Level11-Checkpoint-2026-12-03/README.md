# World 1 earned Level 11 checkpoint

Detached QA evidence only. Replayed the unchanged Godot 4.7.2 campaign from Level 1 through Level 10 on the exact [green #142 integration merge](https://github.com/ksolo21-web/HAVENLINE/commit/2bd2f5eff37d2971fa5fa4f118c54b29ce9ecd78). The caller-owned marked profile started empty, retained its save, and proved the final checkpoint in a separate engine process. The test debited 2,516 bundles. The local harness completed in 257.657 seconds under a 270-second evidence-capture wrapper; that exceeds the normal 240-second CI budget on this host and does not override the hosted result (127.23 seconds). Timings are harness timings, not player pacing or phone performance.

The shared fixture is an unmodified generated test save, not from a player account. It starts at settlement level 11 with v18 receipts, no vehicle purchase, and zero carried or stored coal, crude oil, and fuel. Both Level 10 bills use 20 **meat** each. No placement, price, or runtime files changed. This is not proof of playable Level 11: use a copy to test the first coal and refined-fuel tender and the whole Level 11 foot route when a candidate includes that content.

Recreate the emitted payload or copy the production envelope into an explicitly marked disposable QA profile; never overwrite a player save:

```sh
gzip -dc field-inventory-v1.json.gz > field-inventory-v1.json
sha256sum field-inventory-v1.json
python3 -c 'import json,sys; sys.stdout.write(json.load(open("field-inventory-v1.json"))["payload"])' > earned-start-11.json
sha256sum earned-start-11.json
```

See `receipt.json` for the expected hashes. The [APK job](https://github.com/ksolo21-web/HAVENLINE/actions/runs/47113998293/job/144280473672) checked boot and three scenes, but logged `level_data_required False` and did not retain an installable APK. Before handing off the next real Fold7 package, run the [separate registry/ZIP checker](https://github.com/ksolo21-web/HAVENLINE/tree/5ad66ded5c7222988169ad1f34ff029895c62f59/Docs/QA/Android-Campaign-Level-Hash-2026-12-03) against the exact signed package and retain its manifest and digest.
