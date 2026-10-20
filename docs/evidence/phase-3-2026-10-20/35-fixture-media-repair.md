# Explicit synthetic fixture repair and native cleanup verification

20 October 2026, task-only API 35 target B. The `repair_fixture_media` role authenticated with B's existing local QA PIN and opened the original authenticated encrypted source archive.

It retained all SQL rows and restored **four missing synthetic files**, matching the previously recorded per-file hashes. No reset, missing-record insertion, unrelated path replacement or new baseline was used. This is fixture repair after the failed startup cleanup test, **not** proof that the earlier interrupted import recovered correctly.

With the canonical-alias production fix loaded by a successful Dart/Flutter MCP hot restart, the fixture explicitly ran `NoteRepository.recoverUnusedMedia`. All four referenced files survived and their SHA-256 values remained unchanged. Integration driver **exit 0**, native assertions passed.

Retained SQL counts: notes 5, attachments 4, tasks 2, subtasks 4, schedules 2, reminders 6, labels 1, links 2. Retained media hashes are the original two source hashes, repeated once for the second import.

Only the previous generated `phase3-crash-ready` marker was removed before the fresh crash scenario, so a stale marker cannot satisfy the new termination checkpoint. The source archive and target database records remain intact. Final process-death acceptance requires a new force-stop and startup using an APK containing the cleanup fix.
