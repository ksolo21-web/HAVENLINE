# Rubber chain sim overlay (draft PR #149, design sim only)

`rubber_chain_overlay.py` runs the **unchanged** published rev 7 sim (`sim/economy_sim.py`, `sim/economy_w1.json`)
and patches an in-memory copy of the model after it is built. It does not write to the published sim files,
the L1–10 pins or any level data.

Switches:
- `--extra X`: extra attended seconds per rubber bundle (Option A: resin visit + attended rack cure). Added to the
  handling seconds of every item that shows rubber (L27 `snow_truck`, L31–50 bills), and to rubber's wood-equivalent
  used by NG1/M1.
- `--share F`: fraction of each L31–40 level's rubber bundles moved to fuel (0.5 = Kaleb's 0.5% share cut).
  Spread over items in proportion (largest remainder). L27 and L41–50 untouched.
- `--tap-raids [--tap-share 0.10]`: from L26 the resin taps take that share of the raid's gate-side damage
  (moved off the gate). Tap repair = ceil(0.35 × 20 wood / 10 stone × missing/24). A broken tap is not a W3 failure.
  The tap block is a verbatim copy of `Run.apply_damage` with only the tap lines added.

Checks: with every switch off, the checks equal the published baseline (20 and 200 runs, seed 8501);
with `--tap-raids --tap-share 0` they also match.

Examples:
```
python3 sim/rubber_chain/rubber_chain_overlay.py --extra 5 --share 0.5 --tap-raids --runs 20 --seed 8501
python3 sim/rubber_chain/rubber_chain_overlay.py --extra 0.75 --share 0.5 --runs 200 --seed 8501
```
