# Havenline T09 independent review reproduction

Review candidate `3083f56e7a578038b0fa2c36a3ba404a65e930dd` has Level 1 project tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`. The active source binding contains separate approval policy and game identities. The bundle carries the pinned canonical evaluator and policy, two actual field-to-depot A/V clips and their readback, the locked reference stills, motion originals examined by the independent reviewer, and the original review answers.

`Evidence/Independent-runtime-dependencies.json` records 979/979 matching source blobs and identifies the 52 stable rig/art/scene/motion dependencies and the separately inspected wolf Sprite3D warning glyph. `Evidence/Native-C3-exhibits.json` and `Evidence/Native-C4-exhibits.json` bind individual native photos and crop bounds to current runs. Both timed and original motion receipts are retained. `Evidence/Opening/Opening-readback.json` binds the continuous one-axe setup, physics timing and actual viewport inputs. `Evidence/Earned-prior-checkpoint/Verified-upgrade-receipt.json` retains the documented earlier payment and continuing entitlement for the normal advanced phases. The complete native renderer-produced original packet archives are separately identified by the two route A/V ledgers. This reproduction archive includes the two corresponding continuous, viewable MP4s.

## Revalidate the returned results

Run from the extracted bundle's root. Python 3 and FFmpeg are needed to verify the reviewed motion files.

```sh
candidate=3083f56e7a578038b0fa2c36a3ba404a65e930dd
validator=tools/havenline/production/critic_harness.py
python "$validator" validate-raw --critic C2 --candidate "$candidate" --raw Review/C2-critic-record.json
python "$validator" validate-raw --critic C5 --candidate "$candidate" --raw Review/C5-critic-record.json
python "$validator" validate-raw --critic C4 --candidate "$candidate" --raw Review/C4-specialist/critic-record.json
python "$validator" validate-raw --critic C3 --candidate "$candidate" --raw Review/C3-specialist/critic-record.json
```

## Replay the C3 and C4 independent sessions

The immutable input manifests and actual sent requests are included. The portable archive does not redistribute the local model. Supply the canonical pinned Qwen3.5-9B and matching projector cache and llama.cpp b10809 specified by `Docs/Production/CRITIC_EXECUTION.json`. Bind a free loopback port 8080 in a private network namespace or equivalent local environment. The original canonical request budget, weights, seed, image, temperature and scores are unchanged.

```sh
export HAVENLINE_INDEPENDENT_REVIEW_JOB=1
export HAVENLINE_SPECIALIST_CACHE=/home/agent/.cache/havenline-t01-qwen35
candidate=3083f56e7a578038b0fa2c36a3ba404a65e930dd
python run-bounded-specialist.py --critic C4 --candidate "$candidate" --manifest Review/C4-input.json --out Review/C4-replay
python run-bounded-specialist.py --critic C3 --candidate "$candidate" --manifest Review/C3-input.json --out Review/C3-replay
```

The launcher extends the localhost HTTP read timeout and bounds each observation string to 200 characters after earlier diagnostic runs reached the canonical response limit. Each equality receipt retains both the original and the actual request, with the one response-schema leaf changed. Both launchers leave returned reviewer output untouched and the canonical evaluator checks the original response files. The supplied playbacks and histories support later independent reinspection. C3 and C4 each receive nine unmarked, single-source images and structured measures derived from the same originals. The independent review package retains all three current continuous showing the first one-axe harvest and later distinct paid-camp directions.

This review covers T09 gameplay and reference presentation under the selected desktop-simulated camera and accessibility settings. Combined T10 performance, hardware and owner approval are external gates.
