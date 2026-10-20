# Independent Android target restore — PASS

20 October 2026. Target B: `Noteable_Recovery_B_API35_20261020`, API 35/x86-64. Explicit `target_retry` retained the same empty databases and locally enrolled target PIN after two safely rejected attempts documented in evidence 30–31. No uninstall, clear-data, wipe or database reset occurred.

After the transport and Android journal fixes, Dart/Flutter MCP hot restart succeeded on B. The native integration fixture completed in **1 minute 13 seconds**, Android output `All tests passed`; integration driver **exit 0**.

## Clean restore comparison

Every canonical table hash matched installation A after inverse ID normalization. All fields, rich text, completed subtask state, timestamps and cross-database references participated; device notification handles and physical media paths were intentionally normalized. Media comparisons use actual SHA-256 bytes.

| Entity | Source A | Clean target B |
| --- | ---: | ---: |
| Notes | 2 | 2 |
| Attachments | 2 | 2 |
| Tasks | 1 | 1 |
| Subtasks | 2 | 2 |
| Schedules | 1 | 1 |
| Reminders | 3 | 3 |
| Labels | 1 | 1 |
| Label links | 1 | 1 |
| Portable fixture preferences | 4 | 4 |

Media SHA-256: `43da262c945a88ec7c735fe53b1130acbee8d54127ad65d34d1d713d5cede7d7`, `01aef6ca527f58b1a0b9fcaa1f5021c0edd4dfe5505dd8da3ddd7037f2ee47d6`.

Preferences verified: locale `fr`, font scale `1.2`, attachments sort `nameAz`, task focus sort `priority`. Source credentials were absent before local enrollment. Private imported notes granted no read access; correct target PIN authorized reading, and relocking denied associated attachments.

## Native negative and merge scenarios

All passed: wrong backup passphrase with an authorized restore session; corrupt authenticated ciphertext; valid encryption with incorrect manifest checksum; canceled import after notes commit; collision-safe second import preserving existing rows; and accurate legacy notes-only import with an omission warning.

The actual low-storage fixture reached **11,718,656 available bytes**. Restore failed explicitly for insufficient storage with existing counts unchanged. The generated filler was removed in `finally`; a later `df` showed over 4 GiB free. No installation was attempted while low on space.

After merge and one legacy note, the retained before-crash baseline is: notes 5, attachments 4, tasks 2, subtasks 4, schedules 2, reminders 6, labels 1, label links 2. Both original media hashes appear twice, proving duplicate import retained each file's bytes. Actual process-death recovery is a separate check.
