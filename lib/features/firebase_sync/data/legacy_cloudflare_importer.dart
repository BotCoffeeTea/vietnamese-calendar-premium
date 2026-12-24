import '../../settings/data/backup_service.dart';
import '../../sync/data/sync_service.dart';
import '../domain/firebase_sync_remote.dart';
import 'sync_engine.dart';

class LegacyVaultImportException implements Exception {
  const LegacyVaultImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

class LegacyImportResult {
  const LegacyImportResult({
    required this.events,
    required this.notes,
    required this.favorites,
    required this.history,
    required this.settings,
  });

  final int events;
  final int notes;
  final int favorites;
  final int history;
  final bool settings;

  int get total => events + notes + favorites + history + (settings ? 1 : 0);
}

/// Lấy ảnh chụp vault từ SyncService Cloudflare hiện có (giữ nguyên mã cũ).
class SyncServiceLegacyVaultSource implements LegacyVaultSource {
  SyncServiceLegacyVaultSource(this._syncService);

  final SyncService _syncService;

  @override
  Future<Map<String, Object?>?> fetchPayload() =>
      _syncService.fetchLegacyPayload();
}

/// Nhập vault Cloudflare cũ vào dữ liệu trên máy để Sync Engine Firebase
/// mã hóa và đẩy lên Firestore ở lần đồng bộ kế tiếp.
///
/// Không xóa hay sửa mã Cloudflare; chỉ đọc ảnh chụp đã mã hóa của máy chủ cũ.
class LegacyCloudflareVaultImporter {
  LegacyCloudflareVaultImporter({
    required LegacyVaultSource source,
    required BackupService backup,
    required FirebaseSyncEngine engine,
  })  : _source = source,
        _backup = backup,
        _engine = engine;

  final LegacyVaultSource _source;
  final BackupService _backup;
  final FirebaseSyncEngine _engine;

  Future<LegacyImportResult> importVault() async {
    Map<String, Object?>? payload;
    try {
      payload = await _source.fetchPayload();
    } on SyncException catch (error) {
      throw LegacyVaultImportException(error.message);
    }
    if (payload == null) {
      throw const LegacyVaultImportException(
        'Máy chủ Cloudflare chưa có vault để nhập. Hãy đẩy dữ liệu lên máy chủ '
        'cũ trước hoặc bỏ qua bước này.',
      );
    }
    await _backup.restorePayload(payload);
    await _engine.resetLocalSyncState();
    return LegacyImportResult(
      events: _count(payload['events']),
      notes: _count(payload['notes']),
      favorites: _count(payload['prayerFavorites']),
      history: _count(payload['prayerHistory']),
      settings: payload['settings'] is Map<Object?, Object?>,
    );
  }

  int _count(Object? value) => value is List ? value.length : 0;
}
