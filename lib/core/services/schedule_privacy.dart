import '../../data/local/databases/app_drift_database.dart';
import '../../domain/entities/note_entity.dart';
import 'note_authorization.dart';

/// Fail-closed visibility check for a schedule event linked to a note.
///
/// Unlinked schedules (`noteId == null`) remain visible.
/// Note-linked schedules (`noteId != null`) are visible only when:
/// - note metadata has loaded without error,
/// - the linked note exists in [notesById], and
/// - either the note is unlocked, or [authorization] currently allows
///   [NoteOperation.read] for that note ID.
bool isScheduleVisible(
  Schedule event,
  Map<int, NoteEntity> notesById,
  NoteAuthorization authorization, {
  bool notesLoading = false,
  Object? notesError,
}) {
  final linkedId = event.noteId;
  if (linkedId == null) return true;
  if (notesLoading || notesError != null) return false;
  final note = notesById[linkedId];
  if (note == null) return false;
  return !note.isLocked || authorization.allows(linkedId, NoteOperation.read);
}
