# Level 1 campaign exit: #126 / #132 integration map

Exact source comparison only, not a merge or a native run. Base `f2b8af84524c87828a64d93dc1fec0019eb804ba`, [#132 head](https://github.com/ksolo21-web/HAVENLINE/commit/a8d69f468b7672ad108a5ff9df12b0925efebdab), [#126 head](https://github.com/ksolo21-web/HAVENLINE/commit/3ab84c28a9d16a582db6744dade045d969a0faaf).

Of 24 paths changed on both sides relative to their common base, 17 result blobs are identical (including the workshop fixture verified through its two exact blob IDs). Disposable three-way `git merge-file -p` on the other seven merged three cleanly (economy migration, build offer route, minerals) and produced five conflict regions across four test files:

| Conflicting file under HavenlineLevel1/tests | Regions | Preserve / verify in an authorized integration |
|---|---:|---|
| qa_level1_completion.gd | 2 | Keep parameterized purchase lists and ordinary campaign actions/reopen from #126. #132's separate fixture-only phase is not the replacement for those actions. |
| qa_level1_completion.py | 1 | Keep both isolated profile sequences from #126, with 16 historical phases + 10 campaign phases. Preserve the historical writer flag only for an explicit baseline project, durable-byte interruption checks, and separate result paths. |
| qa_snow_truck.gd | 1 | The candidates disagree: #132 expects an L1 garage offer; #126 supplies an intermediate L10 fixture. Neither establishes the owner-plan L27 unlock. Keep any L10 fixture explicitly migration-only, not new-save acceptance. |
| qa_truck_quotes.gd | 1 | Preserve a returning v17 quote and its stored surcharge rather than interpreting the quote test as a fresh L27 price/eligibility check. |

Do not close the sole `campaign-exit` quarantine just because a staged ledger succeeds or because the aggregate is green. First bind the 26-launch ordinary continuation/reopen suite to the exact integrated tree and verify the two-profile results; then take out the temporary expected-failure entry with evidence that the replacement checks are in the aggregate. Verify the accepted nine purchases and earned receipts no longer require owl, tower, or drill in L1. Keep the legacy truck quote checks distinct from the new campaign's data-driven tender and verify separately.

No branch of either PR, production file, fixture, CI workflow, or manifest was changed. The three clean merges are source-only, not test passes.
