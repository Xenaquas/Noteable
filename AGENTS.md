# AGENTS.md — NoteHaven (`Xenaquas/Noteable`)

Before editing any file, every coding agent MUST:

1. Verify the exact repository, branch, and commit SHA (`git status`, `git branch -vv`, `git rev-parse HEAD`).
2. Read `docs/CURRENT_STATUS.md`, `README.md`, and `.agents/rules/notehaven-guardrails.md`.
3. Confirm single-writer ownership: never edit files/branches concurrently with another agent or IDE session.
4. Report any mismatch between your brief, these docs, and the checked-out source before writing code.

## Non-negotiable rules

- **Privacy & security:** Never weaken `lib/core/services/note_authorization.dart`, `lock_service.dart`, `pin_store.dart`, `auth_service.dart`, `capture_protection_service.dart`, `lib/presentation/widgets/privacy_host.dart`, or fail-closed `FLAG_SECURE` handling in `android/app/src/main/kotlin/com/xenaquas/notehaven/MainActivity.kt`.
- **Truthful encryption claims:** Live SQLite databases (`notehaven.db`, `notehaven_drift.db`, with in-place legacy fallback to `second_brain.db` / `second_brain_drift.db`) and app-private media are plaintext at rest. Only exported `.nblbackup` backups are encrypted (Argon2id + AES-256-GCM).
- **Data safety:** Never run destructive Git commands (`reset --hard`, `clean -fd`, force push) or destructive Android commands (`adb uninstall`, `pm clear`, emulator wipe) on data-bearing targets.
- **No secrets in Git/docs:** Never commit `.env`, keystores (`*.jks`, `*.keystore`), `key.properties`, `*.db`, `*.nblbackup`, `*.apk`, `*.aab`, tokens, or real user notes.
- **Verification gate:** Keep `.github/workflows/flutter-privacy.yml` passing (`flutter analyze` with 0 issues and `flutter test` green). Distinguish host unit/widget tests from emulator tests and physical-device acceptance.
- **Release approval:** Only Hamza approves merges to protected `main`, production signing, permanent `applicationId` change, and Play Store publication.
