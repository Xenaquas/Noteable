# Native Acceptance Matrix (03B-R)

## Standard Debug APK (`archive/app-debug-03b-frozen.apk`)
- **Artifact SHA-256**: `106FE935E598793925275A9DA37C1A9D530B8E8FF6681E3D8015A32092A98414` (`237,709,402` bytes)
- **Target**: `emulator-5554` (`NoteHaven_E2E_20261205_Clean`, Android 15 / API 35)

| Area / Case | Status | Evidence / Notes |
| :--- | :--- | :--- |
| Standard APK update-only install (`adb install -r`) | **PASS** | `std_apk_install=0` |
| D1: File Manager / Attachments UI | **PASS** | `evidence/c1_file_manager_portrait.png` (Search, All/Images/Documents/Audio chips, Sort, List/Grid) |
| D3: Notes tab at 2.0x system font scale | **PASS (with minor visual note)** | `evidence/c1_notes_2x.png`: zero overflow; empty-state subtitle right edge touches Squircle FAB at 2.0x |
| Drawer Navigation Routes | **PASS** | `evidence/c1_drawer.png`, `evidence/c1_drawer.xml` |
| Scoped `FLAG_SECURE` ON in Recents | **PASS** | `evidence/c1_flags_recents.txt` (`Window #9 ... fl=LAYOUT_IN_SCREEN SECURE ...`) |
| Scoped `FLAG_SECURE` ON in PIN Setup + black `screencap` | **PASS** | `03b_baseline/evidence/b_flags_pin_on.txt` + `b_pin_blocked.png` (12,504 B black frame) |
| Scoped `FLAG_SECURE` OFF on Public Foreground | **PASS** | `03b_baseline/evidence/b_flags_notes.txt`, `b_flags_settings_off.txt` |

## Integration Suites (`emulator-5554`)
| Suite | Status | Integration APK SHA-256 | Result / Log |
| :--- | :--- | :--- | :--- |
| `integration_test/android_e2e_safe_smoke_test.dart` | **PASS** | `5118FAA1E55E7149C263348C248EDC9C42F7CAE873A099234649AACF5BB8419F` | 1/1 (`00:11`, `03b_baseline/evidence/int_smoke.log`) |
| `integration_test/phase_a_privacy_test.dart` | **PASS** | `49B6B2C1F2F3FD4911D566A3002B9D61DEDDABEED44A88C6F5A463F457C0CBF2` | 8/8 (`00:39`, `03b_baseline/evidence/int_privacy.log`) |
| `integration_test/notehaven_ux_03c_native_test.dart` | **PASS** | `71B3E6011642F14E39D04145399A4E8389E059DBB77F5E165A0F2886CD0C8D1C` | 3/3 (`00:26`, `03b_baseline/evidence/int_ux03c.log`) |
| `integration_test/phase4_reliability_test.dart` (`role=full`) | **PASS** | `5F620721AF2F41A3D118FBA27EDB8E13A95E9FA91C37C95EA91389A74E03E356` | 1/1 (`00:41`, `evidence/int_phase4_reliability.log`) |
| `integration_test/phase3_recovery_test.dart` | **BLOCKED** | — | Requires dual-install SAF orchestration across `source`/`target`/`crash` roles |
| Physical Device Profile & Hardware Acceptance | **BLOCKED** | — | No physical Android device attached |
