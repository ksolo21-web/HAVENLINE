# T11 | Stage shelter collision and walking routes together

**Scoped QA only.** Builds a disabled, invisible test collision hull and a private camp walking graph without charging, writing a receipt, or modifying runtime source. The test uses exact Codex Level 1 `cec9ec89096b4e2bfb7494456f6b4a0c06da8980` and a disposable copy of the organically earned expanded, rescued camp (`305b823e3a86d53628301a2261e663e030b22dbc22b2bed38991e1e56a5ff226`). This profile has no belts, so workers use the camp fallback graph. The hull is not visible art.

- With the shell staged but not exposed, the original live graph and collision both still allow the crossing. The private replacement graph detects the obstacle.
- Without a scoped test authorization, on an injected graph-stage failure, or when the real survivor is moved into the footprint late, neither guard is exposed.
- Once cleared, one synchronous QA handoff swaps the fallback graph and enables collision. A retry is a no-op. On the next physics boundary an actual body test hits the hull, and the assigned game graph provides a four-point detour. Its first route step remains available to the shelf, counter, cooker input, and cooked-output approach.
- QA cleanup restores both original guards. Save bytes and inventory snapshot stay the same. The actor position inputs were staged with the native field physics loop temporarily held; this is not a live timed race or an actual purchase.

**Integration finding:** Replacing the fallback graph alone does not notify the paid conveyor system. The test verified that the live network's current route signature and planner boxes both stayed identical even after the shell was now present in fallback obstacles. Include the canonical shell site/size and revision in the belt cache key and planning inputs, stage both route consumers, and prevent a future layout refresh from erasing the registered shell. This run does not establish that all paid routes can be rebuilt around an arbitrary shelter. It does not implement that fix or authorize real spending.

Replay with `T11_LEVEL1_PROJECT=/path/to/exact/HavenlineLevel1 T11_EARNED_PROFILE=/path/to/marked-disposable-earned-seed bash run.sh`. The runner copies the input before opening it.
