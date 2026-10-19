# Phase 1 evidence (2026-10-20)

Synthetic-data evidence for the Phase 1 foundation work. The Android session used
the disposable AVD `Noteable_Privacy_API35_20261019` (`emulator-5560`), Android
15/API 35, x86_64, 1080x2400. No real user data, account or credential was used.

## Important limitation: secure window

The app sets `FLAG_SECURE` (privacy repair commit 6063142), so `adb screencap`
returns black images for app screens. That is expected, not a blank render.
Proof of `SECURE` is in [logs/14-window-flags-secure.txt](logs/14-window-flags-secure.txt).
UI behaviour is therefore evidenced by `uiautomator` semantic dumps, database
reads and preference reads, not by screenshots. See
[device-state.json](device-state.json) for the sanitized session record.

## Final results

| Artifact | Result |
|---|---|
| logs/15-analyze-final.txt | `No issues found!` (exit 0) |
| logs/16-test-final.txt | 31/31 host tests passed |
| logs/11-integration-android-retry.txt | 8/8 Android integration tests passed (exit 0) |
| logs/18-build-apk-final.txt | debug APK built; 221,896,716 bytes; SHA-256 043806F2... |
| logs/17-known-failures.txt | 2 expected failures (F02, F04) reproduced, exit 1 by design |
| logs/13-emulator-info.txt | device/API/size |
| logs/14-window-flags-secure.txt | `SECURE` flag on the app window |

## Earlier attempts retained

- logs/11-integration-android.txt: first integration attempt stalled after install;
  no test result is claimed from it. The retry completed with 8/8 passing.
- logs/02-analyze-before.txt: 28 diagnostics before the Phase 1 analyzer fixes.
- logs/05-test-baseline.txt is intentionally absent; the baseline run is recorded
  in the report and re-measured by logs/16-test-final.txt.

## Reproduction

Host gates:

```powershell
flutter analyze
flutter test
flutter test test_known_failures   # expected to fail (F02, F04)
flutter build apk --debug
```

Android smoke (isolated AVD only):

```powershell
adb -s emulator-5560 install -r build/app/outputs/flutter-apk/app-debug.apk
adb -s emulator-5560 shell am start -n com.example.digital_memory/.MainActivity
python docs/evidence/phase-1-2026-10-20/android_smoke.py dump
```

`android_smoke.py` is the small read-only ADB UI driver used for the session
(tap by visible text, dump semantics, capture screens). Database and preference
reads used `run-as com.example.digital_memory cat ...`; raw captures are not
committed (only the sanitized [device-state.json](device-state.json) is).
