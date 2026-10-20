# Rejected truncated test transfer and harness repair

20 October 2026, disposable target B, Android API 35.

The first target integration attempt **FAILED** at the expected-completed assertion: the app returned `RestoreStatus.failed` with backup authentication failure before importing records. This is not recorded as a passing restore.

Diagnosis compared private host transfer files with the target bytes without printing credentials:

```text
encrypted archive: sourceBytes=6260, targetBytes=759
targetIsSourcePrefix=True
firstCtrlZ=759
passphrase fixture: exact byte equality=True
hash proof: exact byte equality=True
```

Windows ADB shell stdin treated the encrypted file's first Ctrl-Z byte as EOF. The source encrypted archive SHA-256 is `e0bcc078a0af2cd578a766ef46f6a628de84041ec8745a59b2234096a5860df4`. No application encryption change was made to bypass this failure.

The QA transport now sends base64 ASCII, decodes inside the task-only app sandbox and checks exact read-back equality for every fixture. The corrected archive, passphrase fixture and proof all matched. This transport is retained in `test_driver/phase3_android_qa.py`; it refuses the existing data-bearing emulator and physical devices.

The original attempt verified an empty independent target and absence of a source PIN, then enrolled a new target-only synthetic PIN. Retry retains those empty databases and that local credential; it does not uninstall, clear storage or reset databases. The explicit `target_retry` fixture validates this state. Final restore success requires its own subsequent passing result.

Flutter attach initially rejected an unsupported `--no-pub` flag; a second connection attempt supplied the host-forwarded port where attach required the device port and was canceled. With the verified device port, attachment succeeded. Dart/Flutter MCP reported **Hot restart succeeded** on target B only, loading the updated explicit retry fixture. The attach session then detached without stopping the app. None of these initial connection failures counts as a passing Android test.
