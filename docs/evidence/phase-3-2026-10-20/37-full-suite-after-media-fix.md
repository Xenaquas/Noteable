# Complete suite after Android media-alias fix

20 October 2026. Command: `flutter test --no-pub --concurrency=1`.

**155/155 PASS, exit 0**, runner time 3 minutes 39 seconds.

```text
03:39 +155: All tests passed!
```

This complete repetition includes the new real filesystem-alias regression, journal durability regression and all earlier privacy/recovery/editor/layout tests. The preceding complete **154/154** run also passed before the native startup test exposed the media-cleanup bug; that earlier pass is preserved as an intermediate result, not sufficient native proof.

Local command record: `noteable-phase3-full-tests-final-4.txt` in the host temporary directory. Native process-death success is recorded separately in evidence 36. The subsequent availability-only restore switch is checked with focused Settings/preference/alias tests and final analysis/build evidence.
