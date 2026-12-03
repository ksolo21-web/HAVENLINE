# Gathering range feedback

The ordinary gameplay camera follows a player approaching the stone bank, stopping at the edge of the orbit, then moving closer until the real tool touches the stone. The objective and its accessible name both progress through “Mine stone”, “Move closer to mine stone” and “Mining stone”. Open the originals in the two camera folders for native detail.

[1920 × 1080 at normal zoom](Phone-1080p.jpg) · [1968 × 2184 Fold portrait at 2× and enlarged HUD](Fold-portrait-2x.jpg)

The formerly misleading position is outside the actual tool head's reach while the resource remains eligible for selection. The objective can now introduce a material as soon as it is selected. A stationary miss must last a full orbit on the same physical source before the distance hint appears. Only a confirmed player strike marks that particular source as being worked. The current orbit duration plus two physics ticks keeps a regular swing from flickering between labels. Changing targets, switching lead, crossing a discontinuous movement or leaving an encounter restarts the observation.

| Resource and tested bearing | Stationary miss distance | Verified working distance | Orbit duration |
| --- | ---: | ---: | ---: |
| Pine, east-southeast | 3.65 m | 2.06 m | 0.89 s |
| Stone, east-southeast | 3.80 m | 3.06 m | 0.89 s |
| Metal ore, west-northwest | 3.90 m | 3.16 m | 0.89 s |
| Metal ore, ten orbiting axes | 4.50 m | 3.76 m | 0.60 s |

The distances describe these source meshes at the sampled bearings. The 32 reach checks include the first two real hits per source, a stationary miss, the return to a range hint, teleport re-entry, two adjacent sources, a genuine roster switch, hostile priority and the fast orbit. The selected second lead's skinned mesh loaded its expected normal map. The existing guidance suite passed 45 checks. The context suite passed all 22 behavioral checks in both runs, including the director's candidate cap and overflow behavior. Its separate 128-candidate timing check measured 2.452 ms at p95 on the first run and 4.335 ms during concurrent native work on the second. The budget is 3.5 ms. The director implementation has the same digest in both runs. [Reach tests](Native-reach-tests.json) · [Existing suites](Existing-suites.json)

The captures were made on the private working candidate over `df0bfdbd`. The complete project delta to candidate `c9f14d268c480e4f07e519877b90e1c7fa20768f` contains the same four files, verified byte for byte. Both moved the player using the live touch input and used the normal camera. The deposited bank and carried stock were prepared in a disposable test profile. [Runtime and image digests](Source-and-captures.json) · [Source patch](Functional-source.patch)
