# Task and reminder persistence contract

## Task save boundary

The task repository transaction writes the parent, identity-preserving children and reminder intent together. Existing child IDs must belong to that parent and may occur once. A null child submission means unchanged; an empty list means intentional deletion. New rows get IDs; retained rows keep ID, completion and creation time. SQL failure rolls the entire save back. The editor cannot Save during child hydration or another Save. Hydration failure blocks saving. Post-commit list refresh/native failures return the committed identity and a warning, preventing duplicate new-task retries.

| Transition | Persisted intent | Android convergence |
| --- | --- | --- |
| Active → completed | Task completed and all owner reminders canceled in one transaction | Remove pending and active owned notifications |
| Active → deleted | Remove parent/children/label links/reminder rows in one transaction | Missing owner/expected ID cancels native pending; owned-channel active registrations without valid mapping dismiss |
| Due-only change | Preserve previous reminder offset if due and reminder both existed and explicit reminder value was unchanged | Old registration canceled; new UTC instant registered |
| Explicit reminder change/remove | Keep at most one matching future active intent; cancel obsolete rows | Signature comparison cancels/replaces outdated alarm |
| Completed → active | Reactivate matching future reminder, reusing ID where possible | Future-only registration; no overdue catch-up |
| Bulk completion | All selected task/reminder changes in one transaction | One serialized reconciliation after commit |

Canceled rows on retained owners keep handles until cancellation acknowledgement, then clear the device handle. Deletion has authoritative absence rather than an orphan tombstone, preserving snapshot reference validity. Startup always reconciles that absence against native pending/active requests. SQLite and Android are separate resources; a platform failure retains DB intent, exposes retry status and retries on lifecycle/explicit action. No cross-resource atomicity or guaranteed delivery is claimed.

## Initialization and lifecycle

```mermaid
stateDiagram-v2
  [*] --> Unready
  Unready --> Initializing: first caller
  Initializing --> Initializing: concurrent callers await same future
  Initializing --> Ready: initialization and channels succeed
  Initializing --> Unready: error; visible retry status
  Ready --> Reconcile: startup / foreground / background / resume / explicit retry
  Reconcile --> Ready: native comparison converges
  Reconcile --> Ready: error; durable intent retained, retry status
```

Reconciliation serializes native changes and reads under the workspace recovery boundary. It compares all future eligible persisted reminders against the plugin pending-request API; that API is not a complete AlarmManager inventory. Invalid/missing/completed owners are excluded. Registered payloads contain only version, reminder/owner identity, instant, scheduling mode and tone. Content is generic. Tapping routes through existing note authorization and never grants access.

IDs are durable positive signed-32-bit handles. Prefer a free reminder ID; otherwise choose the first free positive handle, reserving all persisted and pending IDs. An unrelated pending request blocks reuse even when a stale persisted mapping names it. Cleanup tracks reminder identity after remapping; it cannot cancel the unrelated ID or erase the new mapping. Active Android records have no payload; cleanup uses the two application-owned reminder channels and valid persisted handles. Active-channel cleanup on Android below API 26 is not certified.

All future one-shot reminders use native zoned scheduling in UTC, including those beyond seven days. Native registrations remain while foregrounded. When notification permission is denied, the open-app fallback consumes due events once; another reconciliation must not swallow them before the timer runs. Existing overdue events do not become catch-up alerts. Status `fired` means elapsed/consumed intent, not proof of OS appearance.

No startup notification/exact-alarm permission prompt occurs. Notification Center explicitly requests standard notification permission and offers retry. Exact access is checked, never requested automatically. If absent, use supported inexactAllowWhileIdle and expose possible delay. If notifications are denied, retain future DB intent and explain that background system alerts are disabled. Resume rechecks actual permission state.

## Android limits and recovery

Existing boot/package-replace receivers restore the plugin native cache; UTC one-shot instants retain absolute time across timezone changes. Clock changes and power restrictions affect wall-clock delivery. A user force-stop suppresses Android alarms until the app is launched again; it is not equivalent to process death or reboot. OEM battery settings, Doze, denied permission and inexact windows prevent a delivery guarantee. See [Android alarm guidance](https://developer.android.com/develop/background-work/services/alarms) and [notification permission guidance](https://developer.android.com/develop/ui/compose/notifications/notification-permission). Native acceptance records registrations and actual appearance separately.

Cross-database notes remain in Sqflite. Soft deletion retains task/schedule references for Undo; presentation uses redacted summaries and scheduling excludes hidden/missing note owners. Within Drift, explicit task deletion removes related children/links/reminders without assuming enabled foreign keys. No database consolidation, credential change, schema rewrite or recurring-task feature is included.
