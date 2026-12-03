# Capacity verdict retest after the assertion-timeout fix

Exact PR #133 head `fecb9ff653ff0719c10ec48c46d7620abfda821f`. Five classifier controls passed. The new fix recognizes a non-empty `failures` array before timeout, but the capacity test writes a boolean `passed`. If capacity emits `passed:false` and is killed during cleanup, the verdict still qualifies for the manifest timeout exemption. This is deterministic replay, not a failure observed during a hosted game run.

| Log | Exit | Raw verdict | Eligible for timeout override |
|---|---|---|---|
| QA failures array | Timeout | FAIL | No |
| Capacity passed:false | Timeout | TIMEOUT | Yes |
| Capacity passed:true | Timeout | TIMEOUT | Yes |
| Capacity passed:false | Code 1 | FAIL | No |
| SCRIPT ERROR | Timeout | TIMEOUT | No |

Reproduce by importing `classify` from the checkout at that SHA and feeding it these five one-line logs. For a timeout, pass `code=None, timed_out=True` and then check the exemption calls `classify(log, 0, False, timeout)`. A failed capacity boolean with the real suite schema should be unexpected even after a timeout. No workflow or PR changed.
