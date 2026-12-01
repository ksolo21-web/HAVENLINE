# World 1 first-bill supply gates

Data-only QA handoff, pinned to draft PR #118 head `7a0f652c0e97229f71c8395ed9a401d083df94d5`. No runtime approvals or changes to L1–50, economy tuning, or either existing PR.

Run `python3 Docs/Production/World1QA/audit_world1_entry_supply.py Data/levels`. The sibling JSON captures source hashes and exact offers. The audit scans all 50 rows, verifies the item totals for the affected levels, and was checked with the unchanged inputs, an altered L11 fuel offer, and a duplicate level.

## Five zero-stock entry witnesses

| Entry | First billed quantities in these new goods | What must work before the bill |
| --- | --- | --- |
| L4 | 2 planks, 2 blocks | Traverse from L3 completion; buy or retain the L1 saw and L2 drill, then produce both outputs with no seeded processed stock. |
| L11 | 4 coal, 3 fuel | Show reachable coal and the designated fuel route; check an empty truck does not gate the only source. Do not count tank fuel as paid inventory. |
| L21 | 5 slate, 4 metal | Reach both sources and accept each typed delivery in storage/plot without substitution. |
| L31 | 8 steel | Open a usable smelter route before the first steel bill; T85 draft yield accounting needs 16 metal and 8 coal for those eight steel. |
| L41 | 5 frame | Open the frame route before the first frame bill; T85 draft accounting needs 5 steel, 10 planks and 5 blocks for five frames, separately from explicit amounts billed on the level. |

L11, L21, L31 and L41 list the same new goods as unlocks in the level that bills them. That is not a demonstrated circular dependency, but the loader must distinguish **available on entry** from **earned after paying the exit bill**. Starting the test with the goods in the wallet would hide the issue. Repeat with the sole producer destroyed and verify the player can rebuild without its own unavailable output. Customer requests need a separate test for the same rule: the data declares order sizes, not concrete requested goods. Do not require pets or unreleased systems to clear an exit.
