# Actual process termination at the cross-database checkpoint

20 October 2026, disposable API 35 target B. The explicit `crash` role was loaded using a successful Dart/Flutter MCP hot restart. It authenticated using B's target-only QA credential and started a merge of the original encrypted source archive.

The fixture waited at `between databases`, after a flushed `phase3-crash-ready` marker. The host then executed `am force-stop` for this package on B only. `pidof` confirmed the process was absent. A read-only copy of the operational journal confirmed the durable state **`notes_written`**. This is actual process termination, not an exception or cancellation simulation.

The first host proof-reader verified the state but its temporary-copy cleanup hit Windows file locking because Python's SQLite context manager had not closed the handle. That host helper exited nonzero; it is not called a completely passing command. After the process exited, the retained copy was reopened read-only, `notes_written` was verified again, the connection was explicitly closed and only the generated ignored proof copy was removed successfully.

By continuation, the host's emulator processes were no longer running. No existing data-bearing AVD was wiped or modified to resume the test. The task AVD's persisted databases and operational intent remain the recovery input. A new ordinary `main.dart` debug build with the Android journal fix is used for startup recovery. Final recovery must independently prove the original counts, media hashes and preferences; this checkpoint alone does not establish recovery success.
