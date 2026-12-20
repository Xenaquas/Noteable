# Build and run

## Prerequisites

- Flutter SDK `3.47.5` / Dart `3.13.4` (declared constraint `^3.9.2` in `pubspec.yaml`).
- Android Studio / Android SDK with a configured emulator or USB debugging device for Android runs.
- Git and PowerShell for the commands below.

Use `flutter doctor -v` to identify missing local SDK components. Flutter package name is `digital_memory`; Android `applicationId` is `com.example.digital_memory` (release blocker); Android launcher label is `NoteHaven`.

## Get dependencies and run

```powershell
flutter pub get
flutter devices
flutter run -d <device-id>
```

## Analyze, test, and build

```powershell
git diff --check
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --debug
```

On 20 December 2026 (`release/notehaven-rc-2026-12-20`), `git diff --check` exited 0, `flutter analyze --no-pub` reported **0 issues**, and `flutter test --no-pub --reporter compact` reported **554 passed, 0 failed, 1 skipped** (`test/android_exported_backup_qa_test.dart`, which requires `NOTEHAVEN_QA_BACKUP_FILE` and `NOTEHAVEN_QA_BACKUP_PASSPHRASE` env vars). No device or emulator was attached (`adb devices -l` empty), and no release keystore is configured. See [Current status](CURRENT_STATUS.md).

## Platform status

Android is the primary target. iOS, web, Linux, macOS, and Windows directories exist as Flutter scaffolding and are not declared supported release targets.

## Database code generation

Drift declarations and generated `*.g.dart` source are part of the Flutter source tree. If table declarations change intentionally, regenerate with:

```powershell
dart run build_runner build --delete-conflicting-outputs
```

Review the generated diff and migration behavior together. The current v2-to-v3 Drift upgrade gap is documented in [Database schema](DATABASE_SCHEMA.md).
