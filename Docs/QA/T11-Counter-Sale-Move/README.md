# Camp Move counter sale: stale preview

Verified on the exact #117 gameplay tree `98452ed03810338e1c18132a50ea97e09cb99bc2` imported at `461084002b78869c1d655f056ad278adc9cdf652`. Compare `bash run.sh <imported project>` with `bash run.sh <isolated copy with candidate.patch applied> --candidate`. Both use disposable saves.

Preview the north counter at x=4, z=-9 while legal. A native customer stages the sale. Confirming at that point correctly refuses to move. When that sale ends, the original preview remains disabled until the player taps the destination again. The candidate refreshes only this transient counter rejection on the first display frame after the sale clears; it never changes relocation eligibility or sale payment. Both cases end with one sale and one retained cash unit, and fresh processes recover the moved counter and cash. 10 baseline observations, 8 candidate checks. Both writer processes log ObjectDB exit warnings; no claims about cleanup, on-device visibility or visual review.

Evidence and scoped patch only. Not applied to #117, production files, or the combined background-save candidate. Recheck with the combined candidate before integrating.
