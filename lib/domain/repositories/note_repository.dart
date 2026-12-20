import '../entities/attachment_entity.dart';
import '../entities/note_entity.dart';
import '../../core/services/note_authorization.dart';

abstract class NoteRepository {
  void notifyWorkspaceChanged();
  Future<int> createEmptyNote({String category = 'Personal'});
  Future<bool> isNoteLocked(int id);
  Future<NoteEntity?> getNote(
    int id, {
    NoteOperation operation = NoteOperation.read,
  });
  Future<NoteEntity?> getNoteSummary(int id);
  Future<List<NoteEntity>> listNotes({bool includeDeleted = false});
  Future<List<NoteEntity>> searchNotes(String query);
  Future<int> upsert(NoteEntity note);
  Future<int> insertNote(NoteEntity note);
  Future<void> updateNote(NoteEntity note);
  Future<int> saveNoteWithAttachments(
    NoteEntity note,
    List<AttachmentEntity> attachments,
  );
  Future<void> deleteNote(int id);
  Future<bool> restoreDeletedNote(int id);
  Stream<void> get changes;

  Future<List<AttachmentEntity>> listAttachments(int noteId);
  Future<Map<int, List<AttachmentEntity>>> getAttachmentsForNotes(
    List<int> noteIds,
  );
  Future<void> replaceAttachments({
    required int noteId,
    required List<AttachmentEntity> attachments,
  });

  /// Lists all attachments across notes.
  Future<List<AttachmentEntity>> listAllAttachments();
}
