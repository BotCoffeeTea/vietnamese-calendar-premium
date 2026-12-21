import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';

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
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await db.delete(
        'prayer_favorites',
        where: 'article_id = ?',
        whereArgs: <Object?>[articleId],
      );
    }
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
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      final count = (existing.first['read_count'] as int?) ?? 1;
      await db.update(
        'prayer_history',
        <String, Object?>{
          'last_read_at': now,
          'read_count': count + 1,
        },
        where: 'article_id = ?',
        whereArgs: <Object?>[articleId],
      );
    }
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
}
