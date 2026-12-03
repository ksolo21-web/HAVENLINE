# Havenline T09 independent review reproduction

Review candidate `43bb3ba45977c79d8ef5c45f04ae8574529125ba` has Level 1 project tree `ac8f59278809c34874e9b1e60195d45943e4034d`. The active source binding contains separate approval policy and game identities. The bundle carries the pinned canonical evaluator and policy, two actual field-to-depot A/V clips and their readback, the locked reference stills, motion originals examined by the independent reviewer, and the original review answers.

`Evidence/Independent-runtime-dependencies.json` records 979/979 matching source blobs and identifies the byte-stable rig, art and animation dependencies. `Evidence/Current-route-provenance.json` binds the original timed scene samples and each selected native JPEG to their own current move-and-deliver run. The complete native renderer-produced original packet archives are separately identified by the two route A/V ledgers. This reproduction archive includes the two corresponding continuous, viewable MP4s.

## Revalidate the returned results

Run from the extracted bundle's root. Python 3 and FFmpeg are needed to verify the reviewed motion files.

```sh
candidate=43bb3ba45977c79d8ef5c45f04ae8574529125ba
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
candidate=43bb3ba45977c79d8ef5c45f04ae8574529125ba
python run-bounded-specialist.py --critic C4 --candidate "$candidate" --manifest Review/C4-input.json --out Review/C4-replay
python run-bounded-specialist.py --critic C3 --candidate "$candidate" --manifest Review/C3-input.json --out Review/C3-replay
```

The launcher extends the localhost HTTP read timeout and bounds each observation string to 200 characters after earlier diagnostic runs reached the canonical response limit. Each equality receipt retains both the original and the actual request, with the one response-schema leaf changed. Both launchers leave returned reviewer output untouched and the canonical evaluator checks the original response files. The supplied playbacks and histories support later independent reinspection. The C3 and C4 model received the sample plates and structured state observations derived from those same originals.

This review covers T09 gameplay and reference presentation under the selected desktop-simulated camera and accessibility settings. Combined T10 performance, hardware and owner approval are external gates.
