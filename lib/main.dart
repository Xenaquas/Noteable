import 'data/local/databases/app_database.dart';
import 'data/repositories/note_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'presentation/view_models/di.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  try {
    await NoteRepository(AppDatabase.instance).recoverUnusedMedia();
  } catch (_) {
    debugPrint('Unused media cleanup deferred; existing data retained.');
  }

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const SecondBrainApp(),
    ),
  );
}
