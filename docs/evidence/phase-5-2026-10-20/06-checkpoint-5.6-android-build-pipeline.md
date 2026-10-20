# Checkpoint 5.6 — Android Build Pipeline & Artifact Verification

**Date:** 2026-10-20  
**Phase:** Phase 5 — Functional Completeness, Android Build & Product QA  
**Target:** Reproducible Android Build Pipeline (`normal-debug.apk` & `universal-preview.apk`)

---

## 1. Build Execution

### Commands Executed
1. **Debug APK:**
   ```bash
   flutter build apk --debug --no-pub
   ```
   - Build Duration: ~72.8 seconds
   - Source Output: `build/app/outputs/flutter-apk/app-debug.apk`
   - Destination: `build/phase5-apks/normal-debug.apk`

2. **Release APK:**
   ```bash
   flutter build apk --release --no-pub
   ```
   - Build Duration: ~833.5 seconds
   - Source Output: `build/app/outputs/flutter-apk/app-release.apk`
   - Destination: `build/phase5-apks/universal-preview.apk`

---

## 2. Artifact Verification

### Artifact Paths and Sizes
| Artifact Name | Path | Size (Bytes) | Size (MB) |
|---|---|---|---|
| `normal-debug.apk` | `build/phase5-apks/normal-debug.apk` | 222,068,904 bytes | ~211.8 MB |
| `universal-preview.apk` | `build/phase5-apks/universal-preview.apk` | 122,850,735 bytes | ~117.2 MB |

### Cryptographic Hashes (SHA-256)
- **`normal-debug.apk`:**
  `23C98D03546641EA38652C9AC493EF15E20E4163CBAFCA7EB8D21484876722C0`
- **`universal-preview.apk`:**
  `1ADF6E50004A253DEAA06F86CBEF49E783C450ECD98450CDBEE1CCC51944A6A5`

### Package & SDK Metadata (`aapt dump badging`)
- **Package Name:** `com.example.digital_memory`
- **Version Code:** `1`
- **Version Name:** `1.0.0`
- **Min SDK Version:** `24` (Android 7.0 Nougat)
- **Target SDK Version:** `36`
- **Launchable Activity:** `com.example.digital_memory.MainActivity`

### Signature Verification (`apksigner verify --verbose`)
- **`normal-debug.apk`:**
  - Verified using v2 scheme (APK Signature Scheme v2): `true`
  - Number of signers: 1
  - Status: `Verifies`
- **`universal-preview.apk`:**
  - Verified using v2 scheme (APK Signature Scheme v2): `true`
  - Number of signers: 1
  - Status: `Verifies`

---

## 3. Build Issues Identified & Resolved
During `assembleRelease`, Gradle encountered a javac compilation failure:
```
error: package dev.flutter.plugins.integration_test does not exist
flutterEngine.getPlugins().add(new dev.flutter.plugins.integration_test.IntegrationTestPlugin());
```
**Root Cause:**
`GeneratedPluginRegistrant.java` in `android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java` had retained an old registration call for `IntegrationTestPlugin` from previous integration test runs. Because `integration_test` is declared strictly as a `dev_dependency` in `pubspec.yaml`, the `integration_test` Android library is omitted from the release runtime classpath, resulting in a compilation error.

**Remediation:**
Removed the dangling `IntegrationTestPlugin` registration block from `GeneratedPluginRegistrant.java`. Release build was then re-run and completed successfully with clean tree-shaken icons and optimized dex packaging.
