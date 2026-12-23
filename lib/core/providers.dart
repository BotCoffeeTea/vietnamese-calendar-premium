import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/calendar/domain/calendar_view_mode.dart';
import '../features/calendar/domain/lich_phap_catalog.dart';
import '../features/calendar/domain/lich_phap_engine.dart';
import '../features/calendar/domain/solar_date.dart';
import '../features/calendar/domain/xuat_hanh.dart';
import '../features/events/data/event_repository.dart';
import '../features/events/data/reminder_scheduler.dart';
import '../features/events/domain/event_models.dart';
import '../features/events/domain/event_occurrence.dart';
import '../features/firebase_sync/data/firebase_client_config.dart';
import '../features/firebase_sync/data/firebase_google_account_gateway.dart';
import '../features/firebase_sync/data/firestore_sync_remote.dart';
import '../features/firebase_sync/data/legacy_cloudflare_importer.dart';
import '../features/firebase_sync/data/settings_record_store.dart';
import '../features/firebase_sync/data/sync_engine.dart';
import '../features/firebase_sync/domain/firebase_sync_remote.dart';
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
import '../features/widget/data/widget_bridge.dart';
import '../features/widget/data/widget_config_store.dart';
import '../features/widget/data/widget_update_manager.dart';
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

final firebaseClientConfigProvider = Provider<FirebaseClientConfig>((ref) {
  return FirebaseClientConfig.fromEnvironment();
});

final googleAccountGatewayProvider = Provider<GoogleAccountGateway>((ref) {
  return FirebaseGoogleAccountGateway(ref.watch(firebaseClientConfigProvider));
});

final firebaseSyncRemoteProvider = Provider<FirebaseSyncRemote>((ref) {
  return FirestoreSyncRemote(ref.watch(firebaseClientConfigProvider));
});

final syncSettingsStoreProvider = Provider<SyncSettingsStore>((ref) {
  return SharedPreferencesSettingsStore();
});

final firebaseSyncEngineProvider = Provider<FirebaseSyncEngine>((ref) {
  return FirebaseSyncEngine(
    database: ref.watch(appDatabaseProvider),
    storage: FlutterSecureKeyValueStore(),
    auth: ref.watch(googleAccountGatewayProvider),
    remote: ref.watch(firebaseSyncRemoteProvider),
    settingsStore: ref.watch(syncSettingsStoreProvider),
    config: ref.watch(firebaseClientConfigProvider),
  );
});

final legacyCloudflareVaultImporterProvider =
    Provider<LegacyCloudflareVaultImporter>((ref) {
  return LegacyCloudflareVaultImporter(
    source: SyncServiceLegacyVaultSource(ref.watch(syncServiceProvider)),
    backup: ref.watch(backupServiceProvider),
    engine: ref.watch(firebaseSyncEngineProvider),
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

final selectedDateProvider = StateProvider<SolarDate>((ref) => _today());

/// Tab đang chọn trong thanh điều hướng chính (0 = Lịch, 3 = Tiện ích).
final appTabIndexProvider = StateProvider<int>((ref) => 0);

final lichPhapCatalogProvider = FutureProvider<LichPhapCatalog>((ref) {
  return LichPhapCatalog.load();
});

final lichPhapDayProvider = FutureProvider.family<LichPhapDayInfo, SolarDate>((
  ref,
  date,
) async {
  final catalog = await ref.watch(lichPhapCatalogProvider.future);
  return LichPhapDayInfo.compute(solar: date, catalog: catalog);
});

final xuatHanhCatalogProvider = FutureProvider<XuatHanhCatalog>((ref) async {
  return XuatHanhCatalog.load();
});

final calendarViewModeProvider = StateProvider<CalendarViewMode>(
  (ref) => CalendarViewMode.month,
);

final eventsProvider = FutureProvider<List<AppEvent>>((ref) async {
  return ref.watch(eventRepositoryProvider).getAll();
});

final occurrencesOnDateProvider =
    FutureProvider.family<List<EventOccurrence>, SolarDate>((ref, date) async {
  return ref.watch(eventRepositoryProvider).occurrencesOn(date);
});

final upcomingEventsProvider = FutureProvider<List<EventOccurrence>>((
  ref,
) async {
  final today = _today();
  return ref
      .watch(eventRepositoryProvider)
      .upcoming(from: today, days: 365, limit: 100);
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

final personalPrayerArticlesProvider = FutureProvider<List<PrayerArticle>>((
  ref,
) async {
  return ref.watch(prayerRepositoryProvider).personalArticles();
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

final widgetConfigStoreProvider = Provider<WidgetConfigStore>((ref) {
  return WidgetConfigStore();
});

final widgetBridgeProvider = Provider<WidgetBridge>((ref) {
  return const MethodChannelWidgetBridge();
});

final widgetUpdateManagerProvider = Provider<WidgetUpdateManager>((ref) {
  return WidgetUpdateManager(
    bridge: ref.watch(widgetBridgeProvider),
    configStore: ref.watch(widgetConfigStoreProvider),
  );
});

SolarDate _today() => SolarDate.fromDateTime(DateTime.now());
