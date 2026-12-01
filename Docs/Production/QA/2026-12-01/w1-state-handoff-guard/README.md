# World 1 progression: guard paid axes and shared repair policy

Independent read-only data check for the upcoming T85 retune. These checks supplement the two economy verifiers; they are not runtime or release tests.

- The [current #118 draft at fdd03ff2](https://github.com/ksolo21-web/HAVENLINE/commit/fdd03ff288d5984347769a8860b15ab208654283) passes all 49 camp-state seams and the axe ladder 1→3→5→7→9. Each paid axe offer is unique, advances its exact tier and has a positive bill. Both JSONs agree that there is no free-repair threshold.
- The [previous #118 draft at 7a0f652c](https://github.com/ksolo21-web/HAVENLINE/commit/7a0f652c0e97229f71c8395ed9a401d083df94d5) produces six findings: pre-owned axe tiers at L4 and L8 (each detected at both entry and purchase), and one obsolete repair exception in each file.
- Five one-defect controls made from the new draft exercise pre-owned axes, repeated offer ID, empty axe bill, obsolete late repair metadata, and a lost truck at L10→L11.
- Does not regenerate levels, change offer prices, replace either verifier, or assert in-game application. If Kaleb approves a new axe ladder or repair policy, update this check in the same review rather than silently relaxing it.

```sh
python3 guard.py /checkout/of/draft
python3 test_guard.py /checkout/of/fdd03ff2 /checkout/of/7a0f652c
```
