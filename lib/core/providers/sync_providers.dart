import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/firebase_sync/data/firebase_client_config.dart';
import '../../features/firebase_sync/data/firebase_google_account_gateway.dart';
import '../../features/firebase_sync/data/firestore_sync_remote.dart';
import '../../features/firebase_sync/data/legacy_cloudflare_importer.dart';
import '../../features/firebase_sync/data/settings_record_store.dart';
import '../../features/firebase_sync/data/sync_engine.dart';
import '../../features/firebase_sync/domain/firebase_sync_remote.dart';
import '../../features/sync/data/sync_service.dart';
import 'backup_providers.dart';
import 'core_providers.dart';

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
