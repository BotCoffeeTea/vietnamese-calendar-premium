import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/local_data_change_notifier.dart';
import '../domain/prayer_article.dart';

class PrayerRepository {
  PrayerRepository(this._database);

  final AppDatabase _database;

  Future<Database> get _db => _database.database;

  Future<Set<String>> favoriteIds() async {
    final db = await _db;
    final rows = await db.query('prayer_favorites');
    return rows.map((row) => row['article_id']! as String).toSet();
  }

  Future<bool> isFavorite(String articleId) async {
    final db = await _db;
    final rows = await db.query(
      'prayer_favorites',
      where: 'article_id = ?',
      whereArgs: <Object?>[articleId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> toggleFavorite(String articleId) async {
    final db = await _db;
    final existing = await db.query(
      'prayer_favorites',
      where: 'article_id = ?',
      whereArgs: <Object?>[articleId],
      limit: 1,
    );
    if (existing.isEmpty) {
      await db.insert(
          'prayer_favorites',
          <String, Object?>{
            'article_id': articleId,
            'created_at': DateTime.now().millisecondsSinceEpoch,
          },
          conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await db.delete(
        'prayer_favorites',
        where: 'article_id = ?',
        whereArgs: <Object?>[articleId],
      );
    }
    LocalDataChangeNotifier.instance.notifyChanged();
  }

  Future<void> recordRead(String articleId) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = await db.query(
      'prayer_history',
      where: 'article_id = ?',
      whereArgs: <Object?>[articleId],
      limit: 1,
    );
    if (existing.isEmpty) {
      await db.insert(
          'prayer_history',
          <String, Object?>{
            'article_id': articleId,
            'last_read_at': now,
            'read_count': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      final count = (existing.first['read_count'] as int?) ?? 1;
      await db.update(
        'prayer_history',
        <String, Object?>{'last_read_at': now, 'read_count': count + 1},
        where: 'article_id = ?',
        whereArgs: <Object?>[articleId],
      );
    }
    LocalDataChangeNotifier.instance.notifyChanged();
  }

  Future<List<String>> recentArticleIds({int limit = 10}) async {
    final db = await _db;
    final rows = await db.query(
      'prayer_history',
      orderBy: 'last_read_at DESC',
      limit: limit,
    );
    return rows.map((row) => row['article_id']! as String).toList();
  }

  /// Các bài văn khấn riêng của người dùng, mới cập nhật trước.
  Future<List<PrayerArticle>> personalArticles() async {
    final db = await _db;
    final rows = await db.query(
      'prayer_personal_articles',
      where: 'deleted_at IS NULL',
      orderBy: 'updated_at DESC',
    );
    return rows.map(_personalFromRow).toList(growable: false);
  }

  /// Lưu (hoặc cập nhật) một bài riêng; giữ nguyên `created_at` nếu đã có.
  Future<void> savePersonalArticle(PrayerArticle article) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = await db.query(
      'prayer_personal_articles',
      columns: <String>['created_at'],
      where: 'id = ?',
      whereArgs: <Object?>[article.id],
      limit: 1,
    );
    final createdAt =
        existing.isEmpty ? now : (existing.first['created_at'] as int?) ?? now;
    await db.insert(
        'prayer_personal_articles',
        <String, Object?>{
          'id': article.id,
          'based_on_id': article.basedOnId,
          'title': article.title,
          'category': article.category,
          'occasion': article.occasion,
          'tradition': article.tradition,
          'intro': article.intro,
          'offering_guide': article.offeringGuide,
          'prayer_text': article.prayerText,
          'explanation': article.explanation,
          'source_refs_json': jsonEncode(
            article.sourceReferences
                .map((reference) => reference.toJson())
                .toList(growable: false),
          ),
          'editorial_status': article.editorialStatus.name,
          'license_status': article.licenseStatus.name,
          'version': article.version,
          'created_at': createdAt,
          'updated_at': now,
          'deleted_at': null,
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
    LocalDataChangeNotifier.instance.notifyChanged();
  }

  /// Xóa mềm một bài riêng để không làm mất dữ liệu ngay lập tức.
  Future<void> deletePersonalArticle(String id) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      'prayer_personal_articles',
      <String, Object?>{'updated_at': now, 'deleted_at': now},
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    LocalDataChangeNotifier.instance.notifyChanged();
  }

  PrayerArticle _personalFromRow(Map<String, Object?> row) {
    final references = <PrayerSourceReference>[];
    final raw = row['source_refs_json'] as String?;
    if (raw != null && raw.trim().isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is List<Object?>) {
        for (final item in decoded.whereType<Map<Object?, Object?>>()) {
          references.add(
            PrayerSourceReference.fromJson(
              item.map((key, value) => MapEntry(key.toString(), value)),
            ),
          );
        }
      }
    }
    return PrayerArticle(
      id: row['id']! as String,
      title: row['title']! as String,
      category: row['category']! as String,
      occasion: (row['occasion'] as String?) ?? '',
      tradition: (row['tradition'] as String?) ?? '',
      intro: (row['intro'] as String?) ?? '',
      offeringGuide: (row['offering_guide'] as String?) ?? '',
      prayerText: row['prayer_text']! as String,
      explanation: (row['explanation'] as String?) ?? '',
      sourceReferences: List<PrayerSourceReference>.unmodifiable(references),
      editorialStatus: PrayerEditorialStatus.fromName(
        row['editorial_status'] as String?,
      ),
      licenseStatus: PrayerLicenseStatus.fromName(
        row['license_status'] as String?,
      ),
      version: (row['version'] as String?) ?? '1.0',
      basedOnId: row['based_on_id'] as String?,
      isPersonal: true,
    );
  }
}
