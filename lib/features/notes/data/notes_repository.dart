import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/local_data_change_notifier.dart';
import '../domain/note_item.dart';

class NotesRepository {
  NotesRepository(this._database);

  final AppDatabase _database;

  Future<Database> get _db => _database.database;

  Future<List<NoteItem>> getAll({bool includeDeleted = false}) async {
    final db = await _db;
    final rows = await db.query(
      'notes',
      where: includeDeleted ? null : 'deleted_at IS NULL',
      orderBy: 'updated_at DESC',
    );
    return rows.map(NoteItem.fromMap).toList(growable: false);
  }

  Future<void> save(NoteItem note) async {
    final db = await _db;
    await db.insert(
      'notes',
      note.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    LocalDataChangeNotifier.instance.notifyChanged();
  }

  Future<void> softDelete(NoteItem note) async {
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      'notes',
      <String, Object?>{'deleted_at': now, 'updated_at': now},
      where: 'id = ?',
      whereArgs: <Object?>[note.id],
    );
    LocalDataChangeNotifier.instance.notifyChanged();
  }
}
