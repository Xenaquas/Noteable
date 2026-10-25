# Project context

## Product vision

NoteHaven is a personal workspace for capturing thoughts, writing and revisiting notes, tracking follow-up tasks, and keeping dated commitments visible. The intended experience is calm, private by default, and useful without a cloud account.

## Use cases

1. Capture an idea as a note, edit it with rich text, and find it later by search, category, or pin.
2. Keep a note behind an authorization flow when it should not be casually visible in the app.
3. Turn follow-up work into tasks and subtasks, optionally linked to a note.
4. Review tasks and scheduled events in one time-oriented workspace.
5. Export a portable, passphrase-protected workspace backup and restore it locally.

## Product and repository identity

- Product name in Flutter: **NoteHaven**.
- Existing GitHub repository: **Xenaquas/Noteable**; repository name remains unchanged.
- Flutter package: `digital_memory`.
- Android application ID: `com.example.digital_memory` (release blocker).
- Persistent filenames retain legacy `second_brain` names.

## Design decisions and boundaries

- Local SQLite is the primary persistence boundary; the app does not require a remote account for core workflows.
- Notes/attachments and productivity entities live in separate SQLite databases. Optional note references cross that database boundary and are not database-enforced foreign keys.
- Note locks and app lock are authorization gates. They do not encrypt database rows or media at rest.
- `FLAG_SECURE` remains enabled on Android. Secure capture should use reviewed host rendering or another verified method without clearing the flag.
- Backup encryption protects exported backup files; it is not equivalent to encrypted on-device storage.
- The current branch is a development preview. Release identity, signing, native acceptance, and remaining known limitations must be resolved separately.
