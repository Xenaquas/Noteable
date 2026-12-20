# Source & Artifact Index (03B-R)

- **Repository**: `A:\Android Flutter\digital_memory` (`publish/notehaven-v1-local-history`, `74007ed36be180b70a4edfcce6d9634367b4f7ce` + working tree)
- **Owner-Local Snapshot**: `docs/rebrand/antigravity/template03/03b_native_closure/snapshot/` (`tracked_changes.patch`, `untracked_code_list.txt`, `untracked_code.zip`)
- **Toolchain**: Flutter `3.47.5` (`6a19cca564`), Dart `3.13.4`, DevTools `2.60.0`

## Clean Frozen Manifests (Pre & Post Execution Identical)
| Manifest | Entries | SHA-256 | Notes |
| :--- | :---: | :--- | :--- |
| `build_input_manifest.txt` | 106 | `A24C70092A356C50FF6972317F9323DB084C335A2D41EE7D055F2CC7B6CBB7AD` | Excludes `android/*.iml`, `.kotlin`, `.gradle`, `build`, `local.properties`, `.idea` |
| `test_input_manifest.txt` | 76 | `DE315F910417242D4DA825EB75A1EB1B61C03BE973C9F3D1E9ECFD4A414931BA` | Sorted canonical `integration_test/` and `test/` inputs |

## Raw Verification Logs & Artifacts
| Check / Artifact | Result | SHA-256 / Counts | Location |
| :--- | :--- | :--- | :--- |
| Standard Debug APK | Built & exercised | `106FE935E598793925275A9DA37C1A9D530B8E8FF6681E3D8015A32092A98414` (`237,709,402` B) | `03b_baseline/archive/app-debug-03b-frozen.apk` |
| `flutter analyze --no-pub` + `git diff --check` | **PASS** | 0 issues (`39.6s`) | `task-1261.log` |
| `flutter test --no-pub -j 1` | **PASS** | **553 passed, 0 failed, 0 skipped** (`14:36`) | `evidence/flutter_test_j1.log` |
| `flutter test --no-pub` (`default_2`) | **PASS** | **553 passed, 0 failed, 0 skipped** (`02:47`) | `evidence/flutter_test_default_2.log` |
| `flutter test --no-pub` (`default_3` repeat) | **PASS** | **553 passed, 0 failed, 0 skipped** (`02:51`) | `evidence/flutter_test_default_3.log` |
| `flutter test --no-pub` (`default_1` under emulator shutdown) | **FAIL (transient)** | `542 passed, 11 failed` (`S01` + `notification center` x10) | `evidence/flutter_test_default_1.log` |
| `integration_test/phase4_reliability_test.dart` (`role=full`) | **PASS** | 1/1 (`00:41`, APK `5F620721AF2F41A3D118FBA27EDB8E13A95E9FA91C37C95EA91389A74E03E356`) | `evidence/int_phase4_reliability.log` |
| `integration_test/android_e2e_safe_smoke_test.dart` | **PASS** | 1/1 (`00:11`, APK `5118FAA1E55E7149C263348C248EDC9C42F7CAE873A099234649AACF5BB8419F`) | `03b_baseline/evidence/int_smoke.log` |
| `integration_test/phase_a_privacy_test.dart` | **PASS** | 8/8 (`00:39`, APK `49B6B2C1F2F3FD4911D566A3002B9D61DEDDABEED44A88C6F5A463F457C0CBF2`) | `03b_baseline/evidence/int_privacy.log` |
| `integration_test/notehaven_ux_03c_native_test.dart` | **PASS** | 3/3 (`00:26`, APK `71B3E6011642F14E39D04145399A4E8389E059DBB77F5E165A0F2886CD0C8D1C`) | `03b_baseline/evidence/int_ux03c.log` |
