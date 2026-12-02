# Rev 7: order fulfillment before prerequisite completion

[Exact rev 7 simulator](https://github.com/ksolo21-web/HAVENLINE/blob/ca21ddd39b9c6659b492fc196e8892597fa8c4b6/sim/economy_sim.py) and matching configuration, deterministic seed 8501, hands-on, default raids. No data or gameplay changes.

Instrumented the successful sale branch immediately before raw stock debit. Compared the required facility with `self.owned | self.built`. Mappings: meal → cooker; planks → saw; blocks → drill; jerky → smokehouse; caravan → caravan_post; contract → contract_board. In a second run only, added that test to the sale predicate.

| Level | Sold before this prerequisite was complete | Active campaign time (s) |
| --- | --- | ---: |
| 1 | meal: cooker | 90 |
| 2 | blocks: drill | 810 |
| 11 | jerky: smokehouse | 9520 |
| 23 | caravan: caravan_post | 111050 |
| 46 | contract: contract_board | 594400 |

The diagnostic prevented all five premature sales and both runs finished 50 levels. This tests completed sales, not when a customer is first offered those goods; the live loader must separately prove that an unavailable order is not requested. This updates the rev 6 evidence only, not its scope, and does not replace a fresh native playtest.
