import 'dart:io';

import 'package:digital_memory/core/services/note_authorization.dart';
import 'package:digital_memory/data/local/databases/app_database.dart';
import 'package:digital_memory/data/local/databases/app_drift_database.dart';
import 'package:digital_memory/presentation/view_models/attachments_vm.dart';
import 'package:digital_memory/presentation/views/attachments/attachments_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/privacy_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrivacyFixture fixture;
  late AppDriftDatabase drift;
  late int publicNoteId;
  late int lockedNoteId;

  setUpAll(() async {
    fixture = PrivacyFixture();
    await fixture.open(seed: false);
    drift = AppDriftDatabase.inDirectory(fixture.directory.path);

    final db = await AppDatabase.instance.db;
    final now = DateTime.now().millisecondsSinceEpoch;

    // 1. Create a public note
    publicNoteId = await db.insert('notes', {
      'title': 'Public Research Project',
      'content_plain': 'Public notes about ecology and plants',
      'content_json': '[{"insert":"Public notes\\n"}]',
      'category': 'Botanical',
      'created_at': now,
      'updated_at': now,
      'is_locked': 0,
    });

    // 2. Create a locked private note
    lockedNoteId = await db.insert('notes', {
      'title': 'Locked Financial Ledger',
      'content_plain': 'Private numbers and statements',
      'content_json': '[{"insert":"Private numbers\\n"}]',
      'category': 'Finance',
      'created_at': now,
      'updated_at': now,
      'is_locked': 1,
    });

    // 3. Insert attachments for the public note
    // Image file
    final imgFile = File('${fixture.directory.path}/sample_photo.jpg');
    await imgFile.writeAsBytes([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    await db.insert('attachments', {
      'note_id': publicNoteId,
      'type': 'image',
      'path': imgFile.path,
      'name': 'sample_photo.jpg',
      'created_at': now,
      'sort_index': 0,
    });

    // Document file (PDF)
    final pdfFile = File('${fixture.directory.path}/annual_report.pdf');
    await pdfFile.writeAsBytes(List.filled(2048, 42)); // 2 KB
    await db.insert('attachments', {
      'note_id': publicNoteId,
      'type': 'file',
      'path': pdfFile.path,
      'name': 'annual_report.pdf',
      'created_at': now + 1000,
      'sort_index': 1,
    });

    // Audio file
    final audioFile = File('${fixture.directory.path}/voice_memo.mp3');
    await audioFile.writeAsBytes(List.filled(4096, 7)); // 4 KB
    await db.insert('attachments', {
      'note_id': publicNoteId,
      'type': 'audio',
      'path': audioFile.path,
      'name': 'voice_memo.mp3',
      'created_at': now + 2000,
      'sort_index': 2,
    });

    // Missing file (does not exist on disk)
    await db.insert('attachments', {
      'note_id': publicNoteId,
      'type': 'file',
      'path': '${fixture.directory.path}/non_existent_file.docx',
      'name': 'non_existent_file.docx',
      'created_at': now + 3000,
      'sort_index': 3,
    });

    // 4. Insert an attachment for the locked private note
    final privateFile = File('${fixture.directory.path}/confidential_vault.txt');
    await privateFile.writeAsBytes([9, 8, 7]);
    await db.insert('attachments', {
      'note_id': lockedNoteId,
      'type': 'file',
      'path': privateFile.path,
      'name': 'confidential_vault.txt',
      'created_at': now + 4000,
      'sort_index': 0,
    });
  });

  tearDownAll(() async {
    await drift.close();
    await fixture.close();
  });

  setUp(() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  });

  group('Attachments & File Manager Implementation Deep Verification', () {
    test('AttachmentsViewModel formatBytes utility calculates human readable sizes', () {
      expect(AttachmentsViewModel.formatBytes(0), '0 B');
      expect(AttachmentsViewModel.formatBytes(512), '512 B');
      expect(AttachmentsViewModel.formatBytes(2048), '2.0 KB');
      expect(AttachmentsViewModel.formatBytes(1048576 * 3), '3.0 MB');
    });

    test('Locked note attachments are excluded when unauthorized and included when authorized', () async {
      final vm = AttachmentsViewModel(fixture.repo, fixture.authorization);
      await vm.load();

      // When unauthorized, confidential_vault.txt MUST NOT be in items
      expect(vm.items.any((a) => a.name == 'confidential_vault.txt'), isFalse);

      // Total public items should be 4
      expect(vm.items.length, 4);

      // Now authorize the locked note for attachments
      await fixture.authorization.authorize(
        noteIds: [lockedNoteId],
        operation: NoteOperation.attachment,
        authenticate: () async => true,
      );
      await vm.load();

      // Now confidential_vault.txt MUST be visible
      expect(vm.items.any((a) => a.name == 'confidential_vault.txt'), isTrue);
      expect(vm.items.length, 5);

      // Relock and verify it immediately disappears
      fixture.authorization.relock();
      await vm.load();
      expect(vm.items.any((a) => a.name == 'confidential_vault.txt'), isFalse);
      expect(vm.items.length, 4);

      vm.dispose();
    });

    test('Filters correctly partition attachments by category', () async {
      final vm = AttachmentsViewModel(fixture.repo, fixture.authorization);
      await vm.load();

      // Filter: Images
      vm.setFilter(AttachmentFilter.images);
      expect(vm.items.length, 1);
      expect(vm.items.first.name, 'sample_photo.jpg');

      // Filter: Documents
      vm.setFilter(AttachmentFilter.documents);
      expect(vm.items.length, 2); // annual_report.pdf and non_existent_file.docx
      expect(vm.items.any((a) => a.name == 'annual_report.pdf'), isTrue);
      expect(vm.items.any((a) => a.name == 'non_existent_file.docx'), isTrue);

      // Filter: Audio
      vm.setFilter(AttachmentFilter.audio);
      expect(vm.items.length, 1);
      expect(vm.items.first.name, 'voice_memo.mp3');

      // Reset
      vm.setFilter(AttachmentFilter.all);
      expect(vm.items.length, 4);

      vm.dispose();
    });

    test('Search filters attachments by filename and parent note title', () async {
      final vm = AttachmentsViewModel(fixture.repo, fixture.authorization);
      await vm.load();

      // Search by extension / partial name
      vm.setSearchQuery('voice');
      expect(vm.items.length, 1);
      expect(vm.items.first.name, 'voice_memo.mp3');

      // Search by note title
      vm.setSearchQuery('Research');
      expect(vm.items.length, 4);

      // Clear search
      vm.setSearchQuery('');
      expect(vm.items.length, 4);

      vm.dispose();
    });

    test('Sorting by size sorts accurately descending and ascending', () async {
      final vm = AttachmentsViewModel(fixture.repo, fixture.authorization);
      await vm.load();

      vm.setSort(AttachmentSort.sizeDesc);
      // voice_memo (4KB) > annual_report (2KB) > sample_photo (10B) > missing (0B)
      expect(vm.items.first.name, 'voice_memo.mp3');
      expect(vm.items.last.name, 'non_existent_file.docx');

      vm.setSort(AttachmentSort.sizeAsc);
      expect(vm.items.first.name, 'non_existent_file.docx');
      expect(vm.items.last.name, 'voice_memo.mp3');

      vm.setSort(AttachmentSort.nameAz);
      expect(vm.items.first.name, 'annual_report.pdf');

      vm.dispose();
    });

    testWidgets('AttachmentsScreen renders search bar, filter chips, file cards, and missing badge', (tester) async {
      final vm = AttachmentsViewModel(fixture.repo, fixture.authorization);
      await tester.runAsync(vm.load);

      await tester.pumpWidget(
        fixture.app(
          ProviderScope(
            overrides: [attachmentsVmProvider.overrideWith((ref) => vm)],
            child: const AttachmentsScreen(),
          ),
          drift: drift,
          shield: false,
        ),
      );
      await tester.pumpAndSettle();

      // Verify AppBar and Search TextField
      expect(find.text('Attachments'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      // Verify Filter Chips
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Images'), findsOneWidget);
      expect(find.text('Documents'), findsOneWidget);
      expect(find.text('Audio'), findsOneWidget);

      // Verify File Cards are rendered
      expect(find.text('sample_photo.jpg'), findsOneWidget);
      expect(find.text('annual_report.pdf'), findsOneWidget);
      expect(find.text('voice_memo.mp3'), findsOneWidget);
      expect(find.text('non_existent_file.docx'), findsOneWidget);

      // Verify Missing badge is rendered for non_existent_file
      expect(find.text('Missing'), findsOneWidget);

      // Verify linked note subtitle
      expect(find.text('From: Public Research Project'), findsWidgets);

      // Tap on filter chip 'Audio'
      await tester.tap(find.text('Audio'));
      await tester.pumpAndSettle();

      expect(find.text('voice_memo.mp3'), findsOneWidget);
      expect(find.text('sample_photo.jpg'), findsNothing);

      // Test Search in UI
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'photo');
      await tester.pumpAndSettle();

      expect(find.text('sample_photo.jpg'), findsOneWidget);
      expect(find.text('annual_report.pdf'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('AttachmentsScreen toggles between List and Grid views and changes sort', (tester) async {
      final vm = AttachmentsViewModel(fixture.repo, fixture.authorization);
      await tester.runAsync(vm.load);

      await tester.pumpWidget(
        fixture.app(
          ProviderScope(
            overrides: [attachmentsVmProvider.overrideWith((ref) => vm)],
            child: const AttachmentsScreen(),
          ),
          drift: drift,
          shield: false,
        ),
      );
      await tester.pumpAndSettle();

      // Check toolbar presence
      expect(find.text('Sort by: '), findsOneWidget);
      expect(find.byTooltip('Grid view'), findsOneWidget);
      expect(find.byTooltip('List view'), findsOneWidget);

      // Default is list view
      expect(vm.isGrid, isFalse);

      // Switch to Grid view
      await tester.tap(find.byTooltip('Grid view'));
      await tester.pumpAndSettle();
      expect(vm.isGrid, isTrue);

      // Verify grid items render
      expect(find.text('sample_photo.jpg'), findsOneWidget);
      expect(find.text('annual_report.pdf'), findsOneWidget);

      // Switch back to List view
      await tester.tap(find.byTooltip('List view'));
      await tester.pumpAndSettle();
      expect(vm.isGrid, isFalse);

      // Verify sort dropdown
      await tester.tap(find.text('Date (Newest)'));
      await tester.pumpAndSettle();

      expect(find.text('Name (A–Z)'), findsWidgets);
      await tester.tap(find.text('Name (A–Z)').first);
      await tester.pumpAndSettle();

      expect(vm.sort, AttachmentSort.nameAz);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Attachment actions menu shows preview, open linked note, share and remove', (tester) async {
      final vm = AttachmentsViewModel(fixture.repo, fixture.authorization);
      await tester.runAsync(vm.load);

      await tester.pumpWidget(
        fixture.app(
          ProviderScope(
            overrides: [attachmentsVmProvider.overrideWith((ref) => vm)],
            child: const AttachmentsScreen(),
          ),
          drift: drift,
          shield: false,
        ),
      );
      await tester.pumpAndSettle();

      // Tap on the first attachment's 3-dots action menu
      final moreButtons = find.byTooltip('Attachment actions');
      expect(moreButtons, findsWidgets);

      await tester.tap(moreButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Preview file'), findsOneWidget);
      expect(find.text('Open linked note'), findsOneWidget);
      expect(find.text('Share file'), findsOneWidget);
      expect(find.text('Remove from note'), findsOneWidget);

      // Close menu
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
    });
  });

  group('AttachmentsScreen Responsive & Accessibility Audit', () {
    const viewports = [
      Size(320, 568),
      Size(568, 320),
      Size(360, 640),
      Size(393, 852),
      Size(840, 1180),
      Size(1280, 800),
    ];
    const scales = [1.0, 1.8, 2.0];

    for (final size in viewports) {
      for (final scale in scales) {
        testWidgets(
          'renders list and grid without overflow at ${size.width.toInt()}x${size.height.toInt()} (${scale}x)',
          (tester) async {
            final errors = <String>[];
            final previous = FlutterError.onError;
            FlutterError.onError = (details) {
              errors.add(details.toString());
              previous?.call(details);
            };
            addTearDown(() => FlutterError.onError = previous);

            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final vm = AttachmentsViewModel(fixture.repo, fixture.authorization);
            await tester.runAsync(vm.load);

            final brightness = scale == 2.0 ? Brightness.dark : Brightness.light;
            await tester.pumpWidget(
              MaterialApp(
                theme: ThemeData(
                  useMaterial3: true,
                  colorSchemeSeed: Colors.teal,
                  brightness: brightness,
                ),
                home: MediaQuery(
                  data: MediaQueryData(
                    size: size,
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: ProviderScope(
                    overrides: [attachmentsVmProvider.overrideWith((ref) => vm)],
                    child: const AttachmentsScreen(),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull, reason: errors.join('\n'));
            expect(errors, isEmpty, reason: errors.join('\n'));

            // Verify >= 48dp touch targets for interactive controls
            for (final tooltip in ['List view', 'Grid view', 'Sort attachments']) {
              final finder = find.byTooltip(tooltip);
              if (finder.evaluate().isNotEmpty) {
                final box = tester.getSize(finder.first);
                expect(box.height, greaterThanOrEqualTo(48.0),
                    reason: '$tooltip height ${box.height} < 48dp');
              }
            }
            for (final element in find.byType(IconButton).evaluate()) {
              final box = element.size!;
              expect(box.width, greaterThanOrEqualTo(48.0));
              expect(box.height, greaterThanOrEqualTo(48.0));
            }
            for (final element in find.byType(FilterChip).evaluate()) {
              final box = element.size!;
              expect(box.height, greaterThanOrEqualTo(48.0));
            }

            // Switch to Grid view and verify no overflow either
            await tester.tap(find.byTooltip('Grid view'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: errors.join('\n'));
            expect(errors, isEmpty, reason: errors.join('\n'));

            await tester.pumpWidget(const SizedBox());
          },
        );
      }
    }
  });
}
