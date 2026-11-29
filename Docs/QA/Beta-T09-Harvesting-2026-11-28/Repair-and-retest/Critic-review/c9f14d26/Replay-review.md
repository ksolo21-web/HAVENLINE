# Havenline T09 independent review reproduction

Review candidate `c9f14d268c480e4f07e519877b90e1c7fa20768f` has Level 1 project tree `5f449a9f4540e0d106fdeadb5ad986b7efef2552`. The active source binding contains separate approval policy and game identities. The bundle carries the pinned canonical evaluator and policy, two actual field-to-depot A/V clips and their readback, the locked reference stills, motion originals examined by the independent reviewer, and the original review answers.

`Evidence/Independent-runtime-dependencies.json` records 978/978 matching source blobs and identifies the byte-stable rig, art and animation dependencies. `Evidence/Current-route-provenance.json` binds the original timed scene samples and each selected native JPEG to their own current move-and-deliver run. The complete native renderer-produced original packet archives are separately identified by the two route A/V ledgers. This reproduction archive includes the two corresponding continuous, viewable MP4s.

## Revalidate the returned results

Run from the extracted bundle's root. Python 3 and FFmpeg are needed to verify the reviewed motion files.

```sh
candidate=c9f14d268c480e4f07e519877b90e1c7fa20768f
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
candidate=c9f14d268c480e4f07e519877b90e1c7fa20768f
python run-bounded-c4.py --critic C4 --candidate "$candidate" --manifest Review/C4-input.json --out Review/C4-replay
python run-canonical-long-transport.py --critic C3 --candidate "$candidate" --manifest Review/C3-input.json --out Review/C3-replay
```

The C3 launcher extends only the localhost HTTP read timeout. The C4 launcher also bounds each observation string to 200 characters because the previous unbounded JSON reached the canonical output token limit twice. The C4 request equality proof retains the original request and the one response-schema leaf changed. Both launchers leave returned reviewer output untouched and the canonical evaluator checks the original response files. The supplied playbacks and histories support later independent reinspection. The C3 and C4 model received the sample plates and structured state observations derived from those same originals.

This review covers T09 gameplay and reference presentation under the selected desktop-simulated camera and accessibility settings. Combined T10 performance, hardware and owner approval are external gates.
