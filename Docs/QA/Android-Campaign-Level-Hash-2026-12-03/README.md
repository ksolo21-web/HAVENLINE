# Campaign APK level-file hash witness

A detached witness for the next integrated Fold7 package. Run:

```
python3 check_level_assets.py candidate.apk /path/to/pinned/checkout/HavenlineLevel1
HAVENLINE_SOURCE=/path/to/pinned/checkout/HavenlineLevel1 python3 -m unittest -v
```

The witness enumerates the files in the shipping World 1 registry and compares each APK member's SHA-256 to the source file from the build checkout. A missing member, duplicate, or hash mismatch produces a nonzero exit. Save the manifest alongside the exact build SHA. Export the full project, then run the in-game Level 7 and full-chain playthroughs separately.

Four tests passed using the ten definitions at campaign commit `c751336490b2c848c2005e244d555f01802c66cf` in disposable ZIPs: exact files pass, missing L7 hidden under the old path fails, stale L7 with identical length fails, and duplicate L7 fails. This does not demonstrate the contents of a real APK or certify any install. It does not change CI, the game, or pending PRs.
