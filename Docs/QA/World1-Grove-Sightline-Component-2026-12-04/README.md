# World 1 grove sightline component witness

2026-12-04 UTC. Diagnostic only; does not modify or approve PR #147. Runtime data from clean `174253bdda4bbb977cdd18313ce29e4163869ce9`, headless Godot 4.7.2 `ed1daf0bf`. The production `_proxy_in_sightline` function body is byte-identical at later head `8e57707a4b00cf45548c8ee6f562d4eb9ff6de67`; the later project's batching/render changes were not run.

The script calls the production function, then independently checks the same inputs using cached inverse transforms and grown local bounds. Camera direction and observer positions remain dynamic; the ray is calculated only after the first observer passes the unchanged 12 m distance test. Recorded data uses 228 eligible authored grove/single-tree records and 326 observer/eye combinations, including empty, one/two observers, and 12 m boundary cases. This is a synthetic observer grid over real authored trees, not a normal movement trace.

- 74,328 per-source decisions matched; 2,030 positives, 0 mismatches.
- Median time over ten alternating same-process rounds, in microseconds per complete batch: 105885 baseline vs 81733.5 cached (22.8% lower). Cache setup was 707 µs once. Candidate lower in 10/10 rounds.
- Baseline receipts (µs): 106474, 104999, 108392, 105172, 103959, 106224, 108302, 106606, 105546, 104658.
- Candidate receipts (µs): 82633, 85705, 79553, 80422, 81510, 79517, 83226, 82296, 79999, 81957.

With the game project already imported and an absolute path to the adjacent probe script:

```sh
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
iso=$(mktemp -d /tmp/havenline-grove-probe-XXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
XDG_DATA_HOME="$iso/data" XDG_CONFIG_HOME="$iso/config" XDG_CACHE_HOME="$iso/cache" \
  godot --headless --path HavenlineLevel1 --script /absolute/path/probe.gd \
  -- "--l1-disposable-profile=$p"
```

Next: verify actual scan time and per-source transition parity on the current runtime under one failing same-worker route. Check default-camera yard-edge silhouettes and shadows separately: backdrop trees outside the fixed yard rectangle do not cast even if within the global shadow range, and backdrop batches have a 0.6 LOD bias. No FPS gain, cause of the prior slowdown, Fold7 performance, or visual approval is inferred from this component timing.
