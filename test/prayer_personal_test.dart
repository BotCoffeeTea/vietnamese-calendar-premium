import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/features/events/data/event_repository.dart';
import 'package:vietnamese_calendar_premium/features/notes/data/notes_repository.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/data/prayer_library.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/data/prayer_repository.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/domain/prayer_article.dart';
import 'package:vietnamese_calendar_premium/features/settings/data/backup_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'theme_mode': 'light',
      'font_scale': 1.0,
      'weather_enabled': false,
    });
  });

  Future<({AppDatabase db, PrayerRepository repository})> setup() async {
    final db = AppDatabase(
      databasePath: ':memory:',
      databaseFactoryOverride: databaseFactoryFfi,
    );
    return (db: db, repository: PrayerRepository(db));
  }

  test('lưu, sửa, xóa mềm và đọc lại bài văn khấn riêng', () async {
    final env = await setup();
    final legacy = (await PrayerLibrary.load()).first;
    final copy = PrayerArticle(
      id: 'personal_${legacy.id}_1',
      basedOnId: legacy.id,
      title: '${legacy.title} (bản riêng)',
      category: legacy.category,
      occasion: legacy.occasion,
      tradition: legacy.tradition,
      intro: legacy.intro,
      offeringGuide: legacy.offeringGuide,
      prayerText: '${legacy.prayerText}\nCon tên là …, ngụ tại ….',
      explanation: legacy.explanation,
      sourceReferences: legacy.sourceReferences,
      editorialStatus: legacy.editorialStatus,
      licenseStatus: legacy.licenseStatus,
      version: legacy.version,
      isPersonal: true,
    );

    await env.repository.savePersonalArticle(copy);
    final saved = await env.repository.personalArticles();
    expect(saved.length, 1);
    expect(saved.first.id, copy.id);
    expect(saved.first.isPersonal, isTrue);
    expect(saved.first.basedOnId, legacy.id);
    expect(saved.first.title, copy.title);
    expect(saved.first.prayerText, copy.prayerText);
    expect(saved.first.tradition, legacy.tradition);
    expect(saved.first.sourceReferences.length, legacy.sourceReferences.length);
    expect(
      saved.first.sourceReferences.last.url,
      'https://lichngaytot.com/van-khan-co-truyen.html',
    );
    expect(
      saved.first.editorialStatus,
      PrayerEditorialStatus.needsVerification,
    );
    expect(saved.first.licenseStatus, PrayerLicenseStatus.unverified);
    expect(saved.first.searchText.contains('bản riêng'), isTrue);

    final db = await env.db.database;
    final beforeRows = await db.query('prayer_personal_articles');
    final createdAtBefore = beforeRows.first['created_at'];

    final edited = PrayerArticle(
      id: copy.id,
      basedOnId: copy.basedOnId,
      title: copy.title,
      category: copy.category,
      occasion: copy.occasion,
      tradition: copy.tradition,
      intro: copy.intro,
      offeringGuide: copy.offeringGuide,
      prayerText: 'Nội dung đã sửa.',
      explanation: copy.explanation,
      sourceReferences: copy.sourceReferences,
      editorialStatus: copy.editorialStatus,
      licenseStatus: copy.licenseStatus,
      version: copy.version,
      isPersonal: true,
    );
    await env.repository.savePersonalArticle(edited);
    final afterEdit = await env.repository.personalArticles();
    expect(afterEdit.length, 1);
    expect(afterEdit.first.prayerText, 'Nội dung đã sửa.');
    final afterRows = await db.query('prayer_personal_articles');
    expect(afterRows.first['created_at'], createdAtBefore);

    await env.repository.deletePersonalArticle(copy.id);
    expect((await env.repository.personalArticles()).isEmpty, isTrue);
    final deletedRows = await db.query('prayer_personal_articles');
    expect(deletedRows.length, 1);
    expect(deletedRows.first['deleted_at'], isNotNull);
    await env.db.close();
  });

  test('bài riêng tự soạn có trạng thái riêng và khớp nhóm Thanh Minh',
      () async {
    final env = await setup();
    const own = PrayerArticle(
      id: 'personal_thanh_minh',
      title: 'Văn khấn Tết Thanh Minh của gia đình',
      category: 'Gia tiên',
      occasion: 'Thanh Minh',
      tradition: 'Việt Nam',
      intro: 'Bài riêng do người dùng tự soạn.',
      offeringGuide: 'Hương hoa, trà quả tùy tâm.',
      prayerText: 'Nam mô A Di Đà Phật (3 lần).',
      explanation: 'Đọc trong tinh thần thành kính.',
      sourceReferences: <PrayerSourceReference>[
        PrayerSourceReference(
          title: 'Người dùng tự soạn',
          note:
              'Bài riêng lưu trên thiết bị, chưa có nguồn tham khảo đối chiếu.',
        ),
      ],
      editorialStatus: PrayerEditorialStatus.own,
      licenseStatus: PrayerLicenseStatus.ownContent,
      version: '1.0',
      isPersonal: true,
    );
    await env.repository.savePersonalArticle(own);
    final saved = (await env.repository.personalArticles()).single;
    expect(saved.editorialStatus, PrayerEditorialStatus.own);
    expect(saved.licenseStatus, PrayerLicenseStatus.ownContent);
    expect(saved.sourceReferences.length, 1);
    expect(saved.sourceReferences.first.url, isNull);

    PrayerSearchGroup? thanhMinh;
    for (final group in PrayerLibrary.groups()) {
      if (group.id == 'thanh_minh') thanhMinh = group;
    }
    expect(thanhMinh, isNotNull);
    expect(thanhMinh!.matches(saved), isTrue);
    await env.db.close();
  });

  test(
    'xuất và khôi phục bản sao lưu giữ bài riêng, bản sao lưu cũ không xóa bài riêng',
    () async {
      final env = await setup();
      const own = PrayerArticle(
        id: 'personal_backup_test',
        title: 'Bài riêng sao lưu',
        category: 'Nghi lễ khác',
        occasion: 'Cầu an',
        tradition: 'Việt Nam',
        intro: 'Giới thiệu.',
        offeringGuide: 'Lễ vật.',
        prayerText: 'Nội dung bài riêng.',
        explanation: 'Giải thích.',
        sourceReferences: <PrayerSourceReference>[
          PrayerSourceReference(
            title: 'Người dùng tự soạn',
            note: 'Chưa có nguồn tham khảo đối chiếu.',
          ),
        ],
        editorialStatus: PrayerEditorialStatus.own,
        licenseStatus: PrayerLicenseStatus.ownContent,
        version: '1.0',
        isPersonal: true,
      );
      await env.repository.savePersonalArticle(own);

      final backup = BackupService(
        env.db,
        EventRepository(env.db),
        NotesRepository(env.db),
      );
      final payload = await backup.buildPayload();
      expect(payload['prayerPersonalArticles'], isA<List>());

      final target = await setup();
      final targetBackup = BackupService(
        target.db,
        EventRepository(target.db),
        NotesRepository(target.db),
      );
      await targetBackup.restorePayload(payload);
      final restored = await target.repository.personalArticles();
      expect(restored.length, 1);
      expect(restored.first.id, own.id);
      expect(restored.first.prayerText, own.prayerText);
      expect(restored.first.editorialStatus, PrayerEditorialStatus.own);
      expect(restored.first.licenseStatus, PrayerLicenseStatus.ownContent);

      // Bản sao lưu cũ không có khóa prayerPersonalArticles không được xóa bài riêng.
      final legacyPayload = Map<String, Object?>.from(payload)
        ..remove('prayerPersonalArticles');
      await targetBackup.restorePayload(legacyPayload);
      final preserved = await target.repository.personalArticles();
      expect(preserved.length, 1);
      expect(preserved.first.id, own.id);

      await env.db.close();
      await target.db.close();
    },
  );

  test(
    'ghi nhận lịch sử đọc tăng số lần đọc và giữ thứ tự gần nhất',
    () async {
      final env = await setup();
      await env.repository.recordRead('article-a');
      await Future<void>.delayed(const Duration(milliseconds: 2));
      await env.repository.recordRead('article-b');
      await Future<void>.delayed(const Duration(milliseconds: 2));
      await env.repository.recordRead('article-a');

      expect(
        await env.repository.recentArticleIds(limit: 5),
        <String>['article-a', 'article-b'],
      );
      final db = await env.db.database;
      final rows = await db.query(
        'prayer_history',
        where: 'article_id = ?',
        whereArgs: <Object?>['article-a'],
      );
      expect(rows.single['read_count'], 2);
      await env.db.close();
    },
  );
}
