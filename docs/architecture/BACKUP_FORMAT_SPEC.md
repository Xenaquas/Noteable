# Noteable portable backup format v1

**Implementation:** Phase 3, 20 October 2026. Compatibility depends on the format and database schemas, separately from the app version. Local SQLite and media remain unencrypted at rest. This specification describes portable encryption, not whole-device encryption.

## Container and cryptography

Extension: `.nblbackup`. The new format is a bounded encrypted JSON container, not a ZIP. Avoiding compression in this format removes decompression-bomb and extraction-path ambiguity. Legacy notes-only ZIP import is handled separately by the recovery boundary.

| Offset | Bytes | Meaning |
|---|---:|---|
| 0 | 10 | ASCII `NOTEABLE1` followed by LF |
| 10 | 4 | Unsigned big-endian header byte length, maximum 2048 |
| 14 | Header length | UTF-8 JSON header |
| Following header | Variable | AES-256-GCM ciphertext |
| Final | 16 | GCM authentication tag |

Associated authenticated data is the exact magic, length and header bytes. The header has exactly ten fields: `format=noteable.workspace`, `version=1`, `cipher=aes-256-gcm`, `kdf=argon2id`, `argonVersion=19`, `memoryKiB=19456`, `iterations=2`, `parallelism=1`, base64 `salt` (16 random bytes), base64 `nonce` (12 random bytes). Unknown versions or KDF parameters are rejected before expensive work. Keys are 32 bytes. A new cryptographically random salt and nonce are generated for every artifact.

The established `cryptography` package implements Argon2id and AES-GCM. Parameters match the [OWASP Argon2id minimum profile](https://github.com/OWASP/CheatSheetSeries/blob/master/cheatsheets/Password_Storage_Cheat_Sheet.md): 19 MiB, two iterations, one lane. Encryption, derivation, JSON/base64 encoding and snapshot validation run in worker isolates. Native-device performance remains subject to the recorded Android gate.

The backup passphrase requires at least 12 Unicode code points and at most 1024 UTF-8 bytes. The six-digit app PIN is not accepted. Passphrases, derived keys, PIN verifiers and biometric credentials are never serialized or logged. Derived keys are destroyed and temporary byte buffers cleared where supported; Dart strings/GC memory do not provide a reliable secure-erasure guarantee. Losing the passphrase loses access to the portable backup.

## Authenticated plaintext layout

```text
{
  manifest: { format, formatVersion, appVersion, schemas, createdUtc,
              entities, dataSha256, files, mediaBytes, preferenceCount, scope },
  data: { tables: { notes, attachments, tasks, task_subtasks, schedules,
                    reminders, task_labels, task_label_links }, preferences },
  media: { "media/<uuid>.<safe-extension>": "<base64 bytes>" }
}
```

`formatVersion=1`; `schemas={notes:2,productivity:3}`; source app version currently `1.0.0+1`. `createdUtc` must be a valid UTC timestamp. `entities` contains the exact count of every table. `dataSha256` hashes the UTF-8 JSON encoding of `data`, preserving its encoded member order. Each manifest file is `{path,size,sha256}`; file count, decoded length, SHA-256 and aggregate `mediaBytes` must agree. SHA-256 checksums support record/media verification inside the authenticated payload; they do not replace AEAD authentication.

`scope=workspace` means every supported table, all attachment bytes and portable preferences. This includes hidden/retained notes and their relationships. `scope=note` means exactly one note and its media; productivity tables and preferences must be empty. Single-note export is not advertised as a workspace snapshot.

Exact row fields and types are defined in `WorkspaceSnapshot.schemas`, a strict allowlist. Notes preserve IDs, title/category, Quill document JSON, plain text, lock/pin/deletion flags and millisecond timestamps. Attachments preserve IDs, note IDs, type, display name, MIME, order and creation time; their path becomes a portable media key. Tasks, subtasks, schedules, reminders, labels and label links preserve all persisted supported fields, with UTC integer seconds for Drift timestamps. Device notification IDs are omitted and must be recreated locally. Missing references, duplicate IDs/links/label names, invalid flags/enums/dates and invalid rich documents are errors.

Portable preferences: `theme_mode`, `locale`, `font_family`, `font_size_scale`, `canvas_color`, `text_color`, `highlight_color`, `home_sort`, `home_view_mode`, `focus_sort`, `attachments_filter`, `attachments_sort`. Values have explicit enum/type/range validation. Font scale must be a double from 0.8 through 1.4, matching Settings; supported font families are Inter, Roboto, Open Sans, Lato, Montserrat, Poppins and Merriweather. PIN settings, secure-storage records, biometric state, session grants, auto-lock/device wake settings and device credentials are excluded. New exports include the exact `preferenceCount`; the importer also accepts the earlier v1 manifest without this additive field.

## Bounds and file safety

| Resource | Limit |
|---|---:|
| Authenticated plaintext | 64 MiB |
| Complete encrypted envelope | 64 MiB + 4096 bytes |
| Records across all tables | 100,000 |
| Media entries | 4096 |
| One attachment | 32 MiB |
| Aggregate attachment bytes | 40 MiB |
| One record string | 8 MiB, subject to aggregate encoding bound |

Base64 overhead and record metadata count toward the plaintext bound; reaching any bound rejects the whole export/import with an error. No records or files are silently omitted. Source row counts/byte estimates are checked before bulk reads, followed by exact field and encoded-size checks. Accepted media may be larger in the editor (256 MiB per attachment); such a workspace cannot be portably backed up with this MVP format and must report that limitation.

Portable paths match only `media/<36 lowercase hex-or-hyphen characters>.<1–12 lowercase alphanumeric characters>`. No arbitrary archive path is extracted. The importer must assign fresh owned filenames, validate bytes and remap references. Display names are metadata. Existing missing legacy files prevent a complete backup; the editor retains their references and reports them unavailable instead of inventing bytes.

## Authorization, consistency and publication

Every protected note, including retained deleted rows, requires a live `NoteOperation.export` capability at the backup service boundary. Capabilities are checked during media reads, after encryption/verification and immediately before publishing the app-owned artifact. Revocation, cancellation or write failure prevents publication. `BackupService.listNotes()` also denies enumeration involving protected summaries without export authorization. Old plaintext entry points fail explicitly.

`WorkspaceAccess` serializes note operations, productivity DAO mutations and portable preference writers with snapshot creation. Observers run without the internal mutation lease, so their callbacks cannot bypass writer exclusion. Large file reads are streamed with bounds; copies and the encrypted output are checked by length and SHA-256. No plaintext portable temporary file is created.

Android export uses the system document picker, requires non-null streams, closes writes, then reads the destination back to verify length and SHA-256. Other platforms likewise verify the destination file. A canceled picker is canceled, not saved. An unverified destination retains the encrypted app-owned source and reports the uncertainty. Android Auto Backup and device-transfer rules exclude all workspace/credential domains; `allowBackup=false` adds the cloud-backup opt-out. These exclusions trade OS recovery for the explicit encrypted workflow.

## Restore activation and legacy compatibility

`WorkspaceRestore` validates everything before mutation, assigns fresh IDs and filenames, and remaps every supported relationship. Clean mode requires both databases to have zero records; it never clears a workspace. Merge appends copies and retains existing data and display preferences. Identical name/color labels are reused with a skipped count; conflicting label names receive unique imported names. Allocation reserves current IDs, SQLite sequence values and existing dangling references, preventing accidental binding to unrelated records. Device notification handles are cleared for local reconciliation.

Staging uses `restore-work/<operation UUID>/`, a marker, verified media and SQLite `VACUUM INTO` pre-import copies. Both copies pass integrity checks and size/SHA-256 verification. A separate operational SQLite journal, `noteable_restore_journal.db`, uses `synchronous=FULL` and records intent before activation. Android directory fsync and a free-storage preflight support durable publication. Journal states are `prepared`, `notes_written`, `productivity_written`, `media_published`, `committed`, `rolled_back`. The two SQLite databases and filesystem are separate resources; no cross-database atomicity is claimed.

On failure, compensation checks all reserved-row and promoted-file ownership hashes before deleting only imported additions, restores portable preferences, and verifies pre-import counts. Recovery is idempotent across interruptions; retained pre-import copies support investigation if ownership or storage checks fail. It does not replace or reset databases. SQLite sequence counters may advance after rollback; semantic workspace contents are restored, not byte-identical database files. Startup recovery runs before normal providers and media cleanup. A failed recovery blocks repository reads/writes and hides cached UI until retry succeeds. A durable committed marker remains authoritative even if its acknowledgement fails. Cleanup after a verified commit is retryable and cannot turn a completed import into a false failure.

Results distinguish completed, canceled, failed and recovery-required, with imported/updated/skipped/failed counts and explicit warnings. Canceling before commitment compensates any activated additions. It cannot report restore success. The Settings availability switch was enabled after independent API 35 restore and actual process-death/startup compensation passed. This is a bounded engineering gate; physical-device and overall MVP approval remain separate.

Android journal setup uses a query for the row-returning `journal_mode` PRAGMA and verifies DELETE/FULL durability. Startup media cleanup canonicalizes both stored references and enumerated candidates, accounting for Android `/data/data` and `/data/user/0` aliases; private/deleted references are included without exposing content. Native and real-filesystem regressions guard both failures.

Fresh-device private records require a configured target PIN and a validated restore session before staging/activation, rechecked through final verification. Imported note IDs receive no read/attachment grants. Original PINs/keys are never imported. Legacy list/single-object notes-only ZIPs are bounded to 8 MiB and exactly one safe JSON member. Central/local metadata, compression type, inflated length and CRC must agree; an incremental output limit stops declared-size lies. Absolute/traversal paths, symlinks, encryption, multiple members, unsupported fields and invalid records fail before import. Legacy ZIPs explicitly omit rich text when absent, all media, productivity records and preferences, and never count as full snapshots. Zone-less legacy dates retain local-time interpretation with an explicit warning.

```mermaid
flowchart TD
  A[Authenticate and validate complete input] --> B[Hold workspace access gate]
  B --> C[Verified pre-import copies and staged media]
  C --> D[Durable prepared journal]
  D --> E[Commit notes then productivity then publish media]
  E --> F[Apply preferences and verify rows files relationships]
  F --> G[Durable committed marker]
  G --> H[Refresh UI and retryable cleanup]
  E -->|Failure or cancellation| I[Ownership-checked compensation]
  I --> J{Pre-import state verified?}
  J -->|Yes| K[Report failed or canceled]
  J -->|No| L[Block workspace and retain recovery copies]
  L --> M[Retry before normal startup]
```

```mermaid
flowchart TD
  A[Authorize protected note exports] --> B[Acquire workspace writer gate]
  B --> C[Read both databases and portable preferences]
  C --> D[Bound and checksum attachment bytes]
  D --> E[Validate manifest and all references]
  E --> F[Argon2id and AES-256-GCM in worker isolate]
  F --> G[Decrypt and validate final artifact]
  G --> H[Recheck authorization and cancellation]
  H --> I[Write verified encrypted app-owned file]
  I --> J[Document picker write and destination read-back]
  J --> K{Exact bytes confirmed?}
  K -->|Yes| L[Report saved]
  K -->|No| M[Report unverified and retain encrypted source]
```
