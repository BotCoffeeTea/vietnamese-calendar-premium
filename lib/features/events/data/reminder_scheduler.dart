import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../calendar/domain/solar_date.dart';
import '../domain/event_recurrence.dart';
import 'event_repository.dart';
import 'notification_service.dart';

class ReminderScheduler {
  ReminderScheduler(this._database, this._events);

  final AppDatabase _database;
  final EventRepository _events;

  Future<void> syncAll({required bool enabled}) async {
    await NotificationService.init();
    await NotificationService.cancelAll();
    final db = await _database.database;
    await db.delete('reminders');
    if (!enabled) return;

    final now = DateTime.now();
    final today = SolarDate.fromDateTime(now);
    final events = await _events.getAll();

    for (final event in events) {
      final next = EventRecurrence.nextOccurrence(event, today);
      if (next == null) continue;

      final base = DateTime(
        next.year,
        next.month,
        next.day,
        event.timeMinutes ~/ 60,
        event.timeMinutes % 60,
      );
      final reminderAt = base.subtract(
        Duration(minutes: event.reminderMinutesBefore),
      );
      if (!reminderAt.isAfter(now)) continue;

      final notificationId = NotificationService.stableNotificationId(event.id);
      await NotificationService.scheduleEvent(
        id: notificationId,
        title: event.title,
        body: '${event.kind.label} • ${next.display}',
        scheduledAt: reminderAt,
      );
      await db.insert(
          'reminders',
          <String, Object?>{
            'id': 'reminder_${event.id}',
            'event_id': event.id,
            'event_source': event.source.name,
            'minutes_before': event.reminderMinutesBefore,
            'scheduled_at': reminderAt.millisecondsSinceEpoch,
            'notification_id': notificationId,
            'is_enabled': 1,
            'created_at': now.millisecondsSinceEpoch,
          },
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }
}
