import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/calendar/domain/calendar_view_mode.dart';
import '../features/calendar/domain/solar_date.dart';
import '../features/events/data/event_repository.dart';
import '../features/events/data/reminder_scheduler.dart';
import '../features/events/domain/event_models.dart';
import '../features/events/domain/event_occurrence.dart';
import '../features/notes/data/notes_repository.dart';
import '../features/notes/domain/note_item.dart';
import '../features/prayer_library/data/prayer_library.dart';
import '../features/prayer_library/data/prayer_repository.dart';
import '../features/prayer_library/domain/prayer_article.dart';
import '../features/settings/data/backup_service.dart';
import '../features/settings/domain/app_settings.dart';
import '../features/sync/data/sync_service.dart';
import '../features/settings/presentation/settings_controller.dart';
import '../features/weather/data/weather_repository.dart';
import '../features/weather/data/weather_service.dart';
import '../features/weather/domain/weather_models.dart';
import 'database/app_database.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase.instance;
});

final eventRepositoryProvider = Provider<EventRepository>((ref) {
  return EventRepository(ref.watch(appDatabaseProvider));
});

final prayerRepositoryProvider = Provider<PrayerRepository>((ref) {
  return PrayerRepository(ref.watch(appDatabaseProvider));
});

final notesRepositoryProvider = Provider<NotesRepository>((ref) {
  return NotesRepository(ref.watch(appDatabaseProvider));
});

final notesProvider = FutureProvider<List<NoteItem>>((ref) async {
  return ref.watch(notesRepositoryProvider).getAll();
});

final weatherServiceProvider = Provider<WeatherService>((ref) {
  return WeatherService();
});

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    ref.watch(appDatabaseProvider),
    ref.watch(eventRepositoryProvider),
    ref.watch(notesRepositoryProvider),
  );
});

final syncServiceProvider = Provider<SyncService>((ref) {
  return SyncService(
    ref.watch(appDatabaseProvider),
    ref.watch(backupServiceProvider),
  );
});

final weatherRepositoryProvider = Provider<WeatherRepository>((ref) {
  return WeatherRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(weatherServiceProvider),
  );
});

final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) {
  return ReminderScheduler(
    ref.watch(appDatabaseProvider),
    ref.watch(eventRepositoryProvider),
  );
});

final selectedDateProvider =
    StateProvider<SolarDate>((ref) => _today());

final calendarViewModeProvider =
    StateProvider<CalendarViewMode>((ref) => CalendarViewMode.month);

final eventsProvider = FutureProvider<List<AppEvent>>((ref) async {
  return ref.watch(eventRepositoryProvider).getAll();
});

final occurrencesOnDateProvider =
    FutureProvider.family<List<EventOccurrence>, SolarDate>((ref, date) async {
  return ref.watch(eventRepositoryProvider).occurrencesOn(date);
});

final upcomingEventsProvider =
    FutureProvider<List<EventOccurrence>>((ref) async {
  final today = _today();
  return ref.watch(eventRepositoryProvider).upcoming(
        from: today,
        days: 365,
        limit: 100,
      );
});

final prayerLibraryProvider = FutureProvider<List<PrayerArticle>>((ref) async {
  return PrayerLibrary.load();
});

final prayerFavoritesProvider = FutureProvider<Set<String>>((ref) async {
  return ref.watch(prayerRepositoryProvider).favoriteIds();
});

final prayerRecentProvider = FutureProvider<List<String>>((ref) async {
  return ref.watch(prayerRepositoryProvider).recentArticleIds(limit: 12);
});

final weatherProvider = FutureProvider.autoDispose<WeatherData?>((ref) async {
  final settings =
      ref.watch(settingsProvider).valueOrNull ?? AppSettings.defaults;
  if (!settings.weatherEnabled) return null;
  return ref.watch(weatherRepositoryProvider).getWeather(
        latitude: settings.weatherLatitude,
        longitude: settings.weatherLongitude,
        locationName: settings.weatherLocationName,
      );
});

SolarDate _today() => SolarDate.fromDateTime(DateTime.now());
