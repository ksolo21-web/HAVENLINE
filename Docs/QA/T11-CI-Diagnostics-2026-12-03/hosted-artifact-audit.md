# Hosted T11 artifact audit

Audited December 3, 2026 against [hosted job 142273859642](https://github.com/ksolo21-web/HAVENLINE/actions/runs/46539412971/job/142273859642), artifact `15436311104`. ZIP SHA-256 matched GitHub's metadata: `c4e65cc3524a2433f9885f93e64f6a07fe706dc09daab2931ea5c67161946313`.

The archived revision records commit `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, project tree `98452ed03810338e1c18132a50ea97e09cb99bc2`. A prefix scan found no SCRIPT ERROR, ERROR, Parse Error or WARNING lines in the import or five suite logs. The placement output includes two separate process IDs and a distinct cold-reopen record.

| Suite | Recorded checks |
| --- | ---: |
| Placement (live and cold) | 27 + 2 |
| Raid | 53 |
| Camp controls | 20 |
| Motion/input | 22 |
| Gate routes | 22 |
| **Total** | **146** |

All recorded boolean checks were true; gate routes reported 22 unique checks and an empty error list. The earlier synthetic false-pass witness is a gate weakness, not an observed fault in this archived run. These logs remain evidence for the pushed branch only, not the proposed merge, a full T11 release, or physical Fold7 performance. Manual review and merge validation remain separate. The artifact expires December 14 at 23:50:51 UTC.

Raw member SHA-256:
```text
import.log 21e9e68c3b095b2a7ee261ea9daf6895636a1c4a0787053b842ad7bfe70e4a2b
qa_camp_gate_routes.log 35dbd3188abbb3cbca7af85c024c213d0fc4ad1d7c7268f90286811e9b29ea6c
qa_camp_raid.log 22a8b189a568a5e3656ec3b11f909e2499cc53a6743dfa3f528e37b9f74b45d2
qa_field_camp_controls.log ed42e07efe19f1fa5c13cbd82faa83034cd715bd2efba760b1f5e616b121fa6c
qa_field_run_input.log 6264109c3fb41e29f6d9f81194754b2228f7b52b00722f32350de4d8b1543881
qa_t11_basic_placement.log e201433ced4888c885b7438f76c1cf24904d4c487b8a5e3074809b876b0bfaca
revision.txt c2879400d2c1f929a35d86d8331896133b7d518cc588d4a7a2b2fadaad684f95
```
