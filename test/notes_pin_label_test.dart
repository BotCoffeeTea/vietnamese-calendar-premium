import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/core/theme/app_theme.dart';
import 'package:vietnamese_calendar_premium/core/widgets/surface_card.dart';
import 'package:vietnamese_calendar_premium/features/notes/data/notes_repository.dart';
import 'package:vietnamese_calendar_premium/features/notes/domain/note_item.dart';
import 'package:vietnamese_calendar_premium/features/notes/domain/note_query.dart';
import 'package:vietnamese_calendar_premium/features/notes/presentation/notes_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'theme_mode': 'light',
      'font_scale': 1.0,
      'weather_enabled': false,
      'notifications_enabled': false,
    });
  });

  NoteItem note({
    required String id,
    required String title,
    String content = '',
    bool pinned = false,
    NoteLabel? label,
    required DateTime updatedAt,
  }) {
    return NoteItem(
      id: id,
      title: title,
      content: content,
      pinned: pinned,
      label: label,
      createdAt: DateTime(2024, 1, 1),
      updatedAt: updatedAt,
    );
  }

  Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
    for (
      var attempt = 0;
      attempt < 30 && finder.evaluate().isEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
  }

  Future<void> pumpUntilGone(WidgetTester tester, Finder finder) async {
    for (
      var attempt = 0;
      attempt < 30 && finder.evaluate().isNotEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
  }

  group('NoteQuery', () {
    test('sắp xếp ghim lên đầu, rồi theo ngày cập nhật mới hơn', () {
      final notes = <NoteItem>[
        note(
          id: 'old-pinned',
          title: 'Ghim cũ',
          pinned: true,
          updatedAt: DateTime(2024, 1, 1),
        ),
        note(
          id: 'new-unpinned',
          title: 'Mới không ghim',
          updatedAt: DateTime(2024, 2, 1),
        ),
        note(
          id: 'new-pinned',
          title: 'Ghim mới',
          pinned: true,
          updatedAt: DateTime(2024, 1, 5),
        ),
        note(
          id: 'old-unpinned',
          title: 'Cũ không ghim',
          updatedAt: DateTime(2024, 1, 2),
        ),
      ];
      final sorted = const NoteQuery().apply(notes);
      expect(sorted.map((item) => item.id).toList(), <String>[
        'new-pinned',
        'old-pinned',
        'new-unpinned',
        'old-unpinned',
      ]);
    });

    test('lọc theo nhãn, từ khóa và kết hợp trả về rỗng khi không khớp', () {
      final notes = <NoteItem>[
        note(
          id: 'family',
          title: 'Việc gia đình',
          content: 'Chuẩn bị lễ cúng',
          label: NoteLabel.family,
          updatedAt: DateTime(2024, 1, 3),
        ),
        note(
          id: 'work',
          title: 'Việc công việc',
          content: 'Họp nhóm',
          label: NoteLabel.work,
          updatedAt: DateTime(2024, 1, 2),
        ),
        note(
          id: 'important',
          title: 'Giấy tờ quan trọng',
          content: 'Gia đình cần xem',
          label: NoteLabel.important,
          updatedAt: DateTime(2024, 1, 1),
        ),
      ];

      expect(
        const NoteQuery(
          label: NoteLabel.family,
        ).apply(notes).map((item) => item.id),
        <String>['family'],
      );
      expect(
        const NoteQuery(search: 'gia đình').apply(notes).map((item) => item.id),
        <String>['family', 'important'],
      );
      expect(
        const NoteQuery(
          search: 'họp',
          label: NoteLabel.work,
        ).apply(notes).map((item) => item.id),
        <String>['work'],
      );
      expect(
        const NoteQuery(
          search: 'không có',
          label: NoteLabel.other,
        ).apply(notes),
        isEmpty,
      );
      expect(const NoteQuery(search: ' ', label: null).isActive, isFalse);
      expect(
        const NoteQuery(search: 'a', label: NoteLabel.work).isActive,
        isTrue,
      );
    });
  });

  test(
    'lưu và đọc lại ghim/nhãn cùng ghi chú, tương thích dữ liệu cũ',
    () async {
      final appDb = AppDatabase(
        databasePath: ':memory:',
        databaseFactoryOverride: databaseFactoryFfi,
      );
      addTearDown(appDb.close);
      final repository = NotesRepository(appDb);
      final updatedAt = DateTime(2024, 3, 2, 9, 30);
      final pinned = note(
        id: 'pin-label',
        title: 'Ghi chú quan trọng',
        content: 'Không đổi nội dung văn bản',
        pinned: true,
        label: NoteLabel.important,
        updatedAt: updatedAt,
      );
      await repository.save(pinned);
      final loaded = (await repository.getAll()).single;
      expect(loaded.pinned, isTrue);
      expect(loaded.label, NoteLabel.important);
      expect(loaded.content, 'Không đổi nội dung văn bản');

      final cleared = loaded.copyWith(
        pinned: false,
        clearLabel: true,
        updatedAt: updatedAt,
      );
      expect(cleared.label, isNull);
      expect(cleared.pinned, isFalse);
    },
  );

  test('migration thêm cột ghim/nhãn mà không làm mất ghi chú cũ', () async {
    final db = await databaseFactoryFfi.openDatabase(':memory:');
    addTearDown(db.close);
    await db.execute('''
      CREATE TABLE notes (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        content TEXT NOT NULL DEFAULT '',
        event_id TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');
    await db.insert('notes', <String, Object?>{
      'id': 'old-note',
      'title': 'Ghi chú cũ',
      'content': 'Nội dung cũ',
      'event_id': null,
      'created_at': 1000,
      'updated_at': 2000,
      'deleted_at': null,
    });

    await AppDatabase.upgradeNotesForPinAndLabel(db);

    final rows = await db.query('notes');
    expect(rows, hasLength(1));
    expect(rows.single['title'], 'Ghi chú cũ');
    expect(rows.single['pinned'], 0);
    expect(rows.single['label'], isNull);
  });

  testWidgets('ghim, chọn nhãn và lọc ghi chú trên màn hình Sổ tay', (
    tester,
  ) async {
    final appDb = AppDatabase(
      databasePath: ':memory:',
      databaseFactoryOverride: databaseFactoryFfi,
    );
    addTearDown(appDb.close);
    final repository = NotesRepository(appDb);
    await tester.runAsync(() async {
      await repository.save(
        note(
          id: 'family-note',
          title: 'Việc gia đình',
          content: 'Chuẩn bị lễ cúng',
          label: NoteLabel.family,
          updatedAt: DateTime(2024, 1, 2),
        ),
      );
      await repository.save(
        note(
          id: 'work-note',
          title: 'Việc công việc',
          content: 'Họp nhóm',
          label: NoteLabel.work,
          updatedAt: DateTime(2024, 1, 1),
        ),
      );
    });

    await tester.binding.setSurfaceSize(const Size(900, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[appDatabaseProvider.overrideWithValue(appDb)],
        child: MaterialApp(theme: AppTheme.light(), home: const NotesScreen()),
      ),
    );
    await pumpUntilFound(tester, find.text('Việc gia đình'));
    await tester.pump();

    final workCard = find.ancestor(
      of: find.text('Việc công việc'),
      matching: find.byType(SurfaceCard),
    );
    await tester.tap(
      find.descendant(of: workCard, matching: find.byTooltip('Ghim ghi chú')),
    );
    await pumpUntilFound(tester, find.byTooltip('Bỏ ghim ghi chú'));
    await tester.pump();

    expect(
      tester.getTopLeft(find.text('Việc công việc')).dy <
          tester.getTopLeft(find.text('Việc gia đình')).dy,
      isTrue,
      reason: 'Ghi chú đã ghim phải nằm trên đầu danh sách',
    );

    await tester.tap(find.text('Việc gia đình'));
    await tester.pumpAndSettle();
    expect(find.text('Nhãn màu'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Quan trọng'));
    await tester.pump();
    await tester.tap(find.text('Lưu ghi chú'));
    await pumpUntilGone(tester, find.text('Lưu ghi chú'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilterChip, 'Quan trọng'));
    await tester.pump();
    expect(find.text('Việc gia đình'), findsOneWidget);
    expect(find.text('Việc công việc'), findsNothing);

    await tester.tap(find.widgetWithText(FilterChip, 'Khác'));
    await tester.pump();
    expect(find.text('Không có ghi chú khớp bộ lọc'), findsOneWidget);
    expect(find.text('Xóa lọc'), findsOneWidget);
  });

  testWidgets('hiển thị nhãn màu ở chế độ tối', (tester) async {
    final appDb = AppDatabase(
      databasePath: ':memory:',
      databaseFactoryOverride: databaseFactoryFfi,
    );
    addTearDown(appDb.close);
    final repository = NotesRepository(appDb);
    await tester.runAsync(() async {
      await repository.save(
        note(
          id: 'dark-note',
          title: 'Ghi chú tối',
          label: NoteLabel.important,
          updatedAt: DateTime(2024, 1, 1),
        ),
      );
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[appDatabaseProvider.overrideWithValue(appDb)],
        child: MaterialApp(theme: AppTheme.dark(), home: const NotesScreen()),
      ),
    );
    await pumpUntilFound(tester, find.text('Ghi chú tối'));
    await tester.pump();
    expect(find.text('Quan trọng'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
