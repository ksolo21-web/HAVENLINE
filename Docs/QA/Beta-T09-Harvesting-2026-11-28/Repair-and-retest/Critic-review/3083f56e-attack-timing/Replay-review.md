# Havenline T09 chronological C4 review

This independent review covers the same gameplay candidate `3083f56e7a578038b0fa2c36a3ba404a65e930dd` and project tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`. The first C4 input and outcome remain in the separate current review history. This input contains five new native crops from two chronological attacks by one wolf, seven distinct resource and navigation crops, and two uninterrupted attack excerpts. [Native readback](Review/Observed-attack-playback.md)

## Verify the received review

From the extracted archive, use the pinned policy and validator.

```sh
python tools/havenline/production/critic_harness.py validate-raw \
    --critic C4 --candidate 3083f56e7a578038b0fa2c36a3ba404a65e930dd \
    --raw Review/C4-specialist/critic-record.json
```

The direct response, unchanged score fields, actual request and canonical validation are under Review. The specialist received the hashed board and factual text. The two exact 30 fps attacks and their decoded stereo samples are preserved separately for direct replay. The canonical local specialist transport only accepted the images and text.

## Reproduce the review and attack extracts

The untouched canonical runner and validator are included. Install the Qwen3.5-9B model and matching projector specified in the pinned critic execution policy and use the verified local b10809 runtime. Expose its private loopback listener on port 8080. The historical reproduction shim extends the HTTP read timeout from 1200 to 3600 seconds and caps each observation string at 200 characters. The actual sent request differs only in that schema field. Input images and text, model weights, output tokens, seed, temperature and returned scores retain their canonical values.

```sh
export HAVENLINE_INDEPENDENT_REVIEW_JOB=1
export HAVENLINE_SPECIALIST_CACHE=/home/agent/.cache/havenline-t01-qwen35
python run-bounded-specialist.py --critic C4 \
    --candidate 3083f56e7a578038b0fa2c36a3ba404a65e930dd \
    --manifest Review/C4-input.json --out Review/C4-replay
python bind-attack-intervals.py --out reproduced-attacks
```

Each crop and motion file was hashed before submission. The archive holds the decoded original viewing-copy intervals as lossless video and PCM. The full normal route is the reproducible source of both intervals. [Exact interval and movement record](Evidence/Chronology-raw/Exact-attack-chronology.json)
