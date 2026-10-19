# Phase 2 evidence (2026-10-20)

Synthetic-data evidence for the Phase 2 privacy and authentication verification.
Device: disposable AVD `Noteable_Privacy_API35_20261019` (serial `emulator-5556`),
Android 15 / API 35, 1080x2400. No real user data or credentials were used.

## Secure-screen limitation

The app window sets `FLAG_SECURE`, so `adb screencap` returns black images.
That is expected; see [logs/22-window-flags-secure.txt](logs/22-window-flags-secure.txt).
UI evidence therefore uses `uiautomator` semantic dumps (saved under [logs/](logs/)),
database/preference reads, and deterministic widget tests.

## Contents

| Artifact | Result |
|---|---|
| logs/01-test-baseline.txt | Phase 2 starting host suite: 31/31 passing |
| logs/02-schedule-privacy-red.txt | Test-first reproduction: locked-note reminder threw `StateError: Unlock required` |
| logs/03-schedule-privacy-green.txt | Same test passes after the fix |
| logs/04-security-hardening.txt | 7 new Phase 2 security regressions pass |
| logs/05-analyze.txt | `No issues found!` |
| logs/06-test-full.txt | 39/39 host tests passing |
| logs/08-integration-android.txt | Integration attempt 1: emulator went offline mid-run (infrastructure) |
| logs/09-integration-android.txt | Integration suite: 8/8 passing |
| logs/10-build-apk.txt | Debug APK built; SHA-256 in the log/report |
| logs/11..21 | Sanitized uiautomator dumps for the live scenarios |
| logs/22-window-flags-secure.txt | `SECURE` on the app window |
| device-state.json | Sanitized live-session results and environment |

## Reproduction

Host gates:

```powershell
flutter analyze
flutter test
flutter test test_known_failures   # F02/F04 expected to fail (Phase 3)
flutter build apk --debug
```

Android integration (detect the current serial first):

```powershell
flutter devices
flutter test integration_test/phase_a_privacy_test.dart -d <serial> --no-pub
```

Live checks used the read-only ADB driver
`docs/evidence/phase-1-2026-10-20/android_smoke.py` with `SMOKE_SERIAL` set to the
detected emulator.
