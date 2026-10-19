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
              entities, dataSha256, files, mediaBytes, scope },
  data: { tables: { notes, attachments, tasks, task_subtasks, schedules,
                    reminders, task_labels, task_label_links }, preferences },
  media: { "media/<uuid>.<safe-extension>": "<base64 bytes>" }
}
```

`formatVersion=1`; `schemas={notes:2,productivity:3}`; source app version currently `1.0.0+1`. `createdUtc` must be a valid UTC timestamp. `entities` contains the exact count of every table. `dataSha256` hashes the UTF-8 JSON encoding of `data`, preserving its encoded member order. Each manifest file is `{path,size,sha256}`; file count, decoded length, SHA-256 and aggregate `mediaBytes` must agree. SHA-256 checksums support record/media verification inside the authenticated payload; they do not replace AEAD authentication.

`scope=workspace` means every supported table, all attachment bytes and portable preferences. This includes hidden/retained notes and their relationships. `scope=note` means exactly one note and its media; productivity tables and preferences must be empty. Single-note export is not advertised as a workspace snapshot.

Exact row fields and types are defined in `WorkspaceSnapshot.schemas`, a strict allowlist. Notes preserve IDs, title/category, Quill document JSON, plain text, lock/pin/deletion flags and millisecond timestamps. Attachments preserve IDs, note IDs, type, display name, MIME, order and creation time; their path becomes a portable media key. Tasks, subtasks, schedules, reminders, labels and label links preserve all persisted supported fields, with UTC integer seconds for Drift timestamps. Device notification IDs are omitted and must be recreated locally. Missing references, duplicate IDs/links/label names, invalid flags/enums/dates and invalid rich documents are errors.

Portable preferences: `theme_mode`, `locale`, `font_family`, `font_size_scale`, `canvas_color`, `text_color`, `highlight_color`, `home_sort`, `home_view_mode`. Values have explicit enum/type/range validation. PIN settings, secure-storage records, biometric state, session grants, auto-lock/device wake settings and device credentials are excluded.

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

Checkpoint 3.3 keeps restore unavailable. Checkpoint 3.4 must validate everything before mutation, remap IDs across both databases and media, stage changes, persist a durable journal, preserve verified pre-import database copies, recover interrupted operations before normal DB use, and verify final state. The two SQLite databases and filesystem are separate resources; no cross-database atomicity is claimed.

Fresh-device private records must remain inaccessible until an authenticated target-device credential enrollment is established. Original PINs/keys are never imported. Legacy list/single-object notes-only ZIPs require a bounded, separately identified importer with explicit omissions; unknown or unsafe variants must fail. This compatibility path must not label a legacy archive a complete snapshot.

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
