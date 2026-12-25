import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/local_data_change_notifier.dart';
import '../../calendar/domain/solar_date.dart';
import '../domain/event_models.dart';
import '../domain/event_occurrence.dart';
import '../domain/event_recurrence.dart';

class EventRepository {
  EventRepository(this._database);

  final AppDatabase _database;

  static const List<String> _eventTables = <String>[
    'calendar_events',
    'personal_events',
  ];

  Future<Database> get _db => _database.database;

  Future<List<AppEvent>> getAll({bool includeDeleted = false}) async {
    final db = await _db;
    final events = <AppEvent>[];
    for (final table in _eventTables) {
      final rows = await db.query(
        table,
        where: includeDeleted ? null : 'deleted_at IS NULL',
      );
      final source = table == 'personal_events'
          ? EventSource.personal
          : EventSource.calendar;
      for (final row in rows) {
        events.add(AppEvent.fromMap(row, source: source));
      }
    }
    events.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return events;
  }

  Future<AppEvent?> findById(String id) async {
    final db = await _db;
    for (final table in _eventTables) {
      final rows = await db.query(
        table,
        where: 'id = ?',
        whereArgs: <Object?>[id],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        return AppEvent.fromMap(
          rows.first,
          source: table == 'personal_events'
              ? EventSource.personal
              : EventSource.calendar,
        );
      }
    }
    return null;
  }

  Future<void> save(AppEvent event) async {
    final db = await _db;
    final target = event.source == EventSource.personal
        ? 'personal_events'
        : 'calendar_events';
    final other = event.source == EventSource.personal
        ? 'calendar_events'
        : 'personal_events';

    await db.transaction((txn) async {
      await txn.delete(other, where: 'id = ?', whereArgs: <Object?>[event.id]);
      await txn.insert(
        target,
        event.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.update(
        'reminders',
        <String, Object?>{'event_source': event.source.name},
        where: 'event_id = ?',
        whereArgs: <Object?>[event.id],
      );
    });
    LocalDataChangeNotifier.instance.notifyChanged();
  }

  Future<void> saveAll(List<AppEvent> events) async {
    if (events.isEmpty) return;
    final db = await _db;
    await db.transaction((txn) async {
      for (final event in events) {
        final target = event.source == EventSource.personal
            ? 'personal_events'
            : 'calendar_events';
        final other = event.source == EventSource.personal
            ? 'calendar_events'
            : 'personal_events';
        await txn.delete(
          other,
          where: 'id = ?',
          whereArgs: <Object?>[event.id],
        );
        await txn.insert(
          target,
          event.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    LocalDataChangeNotifier.instance.notifyChanged();
  }

  Future<void> softDelete(AppEvent event) async {
    final db = await _db;
    final table = event.source == EventSource.personal
        ? 'personal_events'
        : 'calendar_events';
    final now = DateTime.now();
    await db.update(
      table,
      <String, Object?>{
        'deleted_at': now.millisecondsSinceEpoch,
        'updated_at': now.millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[event.id],
    );
    LocalDataChangeNotifier.instance.notifyChanged();
  }

  Future<void> restore(AppEvent event) async {
    final db = await _db;
    final table = event.source == EventSource.personal
        ? 'personal_events'
        : 'calendar_events';
    final now = DateTime.now();
    await db.update(
      table,
      <String, Object?>{
        'deleted_at': null,
        'updated_at': now.millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: <Object?>[event.id],
    );
    LocalDataChangeNotifier.instance.notifyChanged();
  }

  Future<List<EventOccurrence>> occurrencesOn(SolarDate date) async {
    final events = await getAll();
    final result = <EventOccurrence>[];
    for (final event in events) {
      final occurrences = EventRecurrence.occurrencesBetween(event, date, date);
      if (occurrences.isNotEmpty) {
        result.add(EventOccurrence(event: event, date: date));
      }
    }
    return result;
  }

  Future<List<EventOccurrence>> upcoming({
    required SolarDate from,
    required int days,
    int limit = 100,
  }) async {
    final end = from.addDays(days);
    final events = await getAll();
    final result = <EventOccurrence>[];
    for (final event in events) {
      final next = EventRecurrence.nextOccurrence(event, from);
      if (next != null && next.compareTo(end) <= 0) {
        result.add(EventOccurrence(event: event, date: next));
      }
    }
    result.sort((a, b) => a.date.compareTo(b.date));
    if (result.length > limit) {
      return result.sublist(0, limit);
    }
    return result;
  }

  Future<int> countActive() async {
    final db = await _db;
    var total = 0;
    for (final table in _eventTables) {
      final rows = await db.rawQuery(
        'SELECT COUNT(*) AS total FROM $table WHERE deleted_at IS NULL',
      );
      final value = rows.isEmpty ? null : rows.first['total'];
      if (value is num) total += value.toInt();
    }
    return total;
  }
}
