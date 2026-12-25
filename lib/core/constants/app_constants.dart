import 'dart:io';

import 'package:path/path.dart' as p;

class AppConstants {
  static const String appName = 'NoteHaven';
  static const String appVersion = '1.0.0';
  static const String packageId = 'com.xenaquas.notehaven';

  // Database filenames (fresh installs use notehaven*.db; existing installs
  // keep reading legacy filenames in place to avoid split-brain/WAL hazards).
  static const String databaseName = 'notehaven.db';
  static const String legacyDatabaseName = 'second_brain.db';
  static const String driftDatabaseName = 'notehaven_drift.db';
  static const String legacyDriftDatabaseName = 'second_brain_drift.db';
  static const int databaseVersion = 1;

  /// Resolves [primary] when present or for fresh installs; otherwise falls
  /// back in place to [legacy] when upgrading an existing workspace.
  static String resolveDatabasePath(
    String directoryPath, {
    required String primary,
    required String legacy,
  }) {
    final primaryPath = p.join(directoryPath, primary);
    if (File(primaryPath).existsSync()) {
      return primaryPath;
    }
    final legacyPath = p.join(directoryPath, legacy);
    if (File(legacyPath).existsSync()) {
      return legacyPath;
    }
    return primaryPath;
  }

  // Categories
  static const List<String> defaultCategories = [
    'Personal',
    'Work',
    'Ideas'
  ];

  // File types
  static const String fileTypeImage = 'image';
  static const String fileTypePdf = 'pdf';
  static const String fileTypeAudio = 'audio';
  static const String fileTypeVideo = 'video';
  static const String fileTypeUrl = 'url';
  static const String fileTypeDocument = 'document';
}