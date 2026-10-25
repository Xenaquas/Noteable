# Build and run

## Prerequisites

- Flutter SDK with Dart `^3.9.2` support as declared in `pubspec.yaml`.
- Android Studio/Android SDK with a configured emulator or USB debugging device for Android runs.
- Git and PowerShell for the commands below.

Use `flutter doctor -v` to identify missing local SDK components. Flutter package name is `digital_memory`; Android application ID is `com.example.digital_memory`.

## Get dependencies and run

```powershell
flutter pub get
flutter devices
flutter run -d <device-id>
```

## Analyze, test, and build

```powershell
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --debug
```

The debug APK is written under `build/app/outputs/flutter-apk/` and is a generated artifact; do not commit it. On this host, `flutter pub get` passed, `flutter analyze --no-pub` reported no issues, and `flutter test --no-pub` passed 371/371 after Flutter temporary output was redirected to a drive with free space. The debug APK build was blocked because this host could not download the configured Gradle wrapper distribution; no fresh APK was produced. See [Current status](CURRENT_STATUS.md).

If Windows temporary storage is low, set `TEMP` and `TMP` to a writable directory with sufficient space for the command. Keep the directory outside the publication set and remove only task-created temporary files.

## Platform status

Android is the primary target. This publication run did not complete an emulator launch because the emulator reported insufficient C: disk space. No physical device was connected. iOS, web, Linux, macOS, and Windows directories are present but are not declared supported release targets by this documentation.

## Database code generation

Drift declarations and generated `*.g.dart` source are part of the Flutter source tree. If table declarations change intentionally, regenerate with:

```powershell
dart run build_runner build --delete-conflicting-outputs
```

Review the generated diff and migration behavior together. The current v2-to-v3 Drift upgrade gap is documented in [Database schema](DATABASE_SCHEMA.md).
