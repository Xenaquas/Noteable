# Checkpoint 4.0 reproductions

Starting implementation `6dc2d92`. Command: flutter test --no-pub --concurrency=1 test/phase4_task_integrity_test.dart. Actual result **0 passed, 2 failed**: title-only subtask resubmission changes IDs/resets completion; completing a task leaves both reminders scheduled. These are intentional red baseline reproductions, not a passing feature checkpoint. Phase 3 prerequisite evidence remains the completed 155-test suite/native recovery and privacy documented in its final report. No Phase 4 source change or schema mutation occurred before this reproduction.
