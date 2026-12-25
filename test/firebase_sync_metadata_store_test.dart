import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/data/sync_local_store.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/data/sync_metadata_store.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/domain/firebase_sync_models.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/domain/firebase_sync_remote.dart';
import 'package:vietnamese_calendar_premium/features/sync/data/sync_service.dart';

class _FakeSettingsStore implements SyncSettingsStore {
  @override
  Future<Map<String, Object?>> readSettings() async => <String, Object?>{};

  @override
  Future<void> writeSettings(Map<String, Object?> values) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  late AppDatabase db;
  late FirebaseSyncLocalStore local;
  late InMemoryKeyValueStore storage;
  late FirebaseSyncMetadataStore metadata;

  setUp(() {
    db = AppDatabase(
      databasePath: ':memory:',
      databaseFactoryOverride: databaseFactoryFfi,
    );
    local = FirebaseSyncLocalStore(db, _FakeSettingsStore());
    storage = InMemoryKeyValueStore();
    metadata = FirebaseSyncMetadataStore(local, storage);
  });

  tearDown(() async {
    await db.close();
  });

  test('checkpoint: ghi/đọc tròn vẹn và giữ nguyên khóa JSON', () async {
    await metadata.writeCheckpoint(
      'vault-1',
      const FirebaseSyncCheckpoint(
        updatedAt: 100,
        lastRevision: 7,
        fullSyncAt: 50,
        syncCount: 3,
        recordRevisions: <String, int>{'event_1': 7, 'note_2': 4},
      ),
    );

    final raw = await local.readMeta('firebase_sync_checkpoint_vault-1');
    expect(raw, isNotNull);
    final decoded = jsonDecode(raw!) as Map<String, Object?>;
    expect(decoded.keys.toSet(), <String>{
      'updatedAt',
      'lastRevision',
      'fullSyncAt',
      'syncCount',
      'revisions',
    });
    expect(decoded['revisions'], <String, Object?>{'event_1': 7, 'note_2': 4});

    final loaded = await metadata.readCheckpoint('vault-1');
    expect(loaded, isNotNull);
    expect(loaded!.updatedAt, 100);
    expect(loaded.lastRevision, 7);
    expect(loaded.fullSyncAt, 50);
    expect(loaded.syncCount, 3);
    expect(loaded.recordRevisions, <String, int>{'event_1': 7, 'note_2': 4});
    expect(await metadata.readCheckpoint('vault-khac'), isNull);
  });

  test('checkpoint: tương thích dữ liệu cũ không có revisions', () async {
    await local.writeMeta(
      'firebase_sync_checkpoint_vault-cu',
      jsonEncode(<String, Object?>{
        'updatedAt': 10,
        'lastRevision': 2,
        'fullSyncAt': 5,
        'syncCount': 1,
      }),
    );
    final old = await metadata.readCheckpoint('vault-cu');
    expect(old, isNotNull);
    expect(old!.updatedAt, 10);
    expect(old.recordRevisions, isEmpty);

    await local.writeMeta(
      'firebase_sync_checkpoint_vault-loi',
      jsonEncode(<String, Object?>{
        'updatedAt': 1,
        'lastRevision': 2,
        'fullSyncAt': 3,
        'syncCount': 4,
        'revisions': <Object?>['khong-phai-map'],
      }),
    );
    final badRevisions = await metadata.readCheckpoint('vault-loi');
    expect(badRevisions, isNotNull);
    expect(badRevisions!.recordRevisions, isEmpty);

    await local.writeMeta(
      'firebase_sync_checkpoint_vault-hon-hop',
      jsonEncode(<String, Object?>{
        'updatedAt': 1,
        'lastRevision': 2,
        'fullSyncAt': 3,
        'syncCount': 4,
        'revisions': <String, Object?>{'event_1': 'sai', 'event_2': 9},
      }),
    );
    final mixed = await metadata.readCheckpoint('vault-hon-hop');
    expect(mixed!.recordRevisions, <String, int>{'event_2': 9});

    await local.writeMeta('firebase_sync_checkpoint_vault-hong', 'khong-json');
    expect(await metadata.readCheckpoint('vault-hong'), isNull);

    await local.writeMeta(
      'firebase_sync_checkpoint_vault-thieu',
      jsonEncode(<String, Object?>{'updatedAt': 1, 'lastRevision': 2}),
    );
    expect(await metadata.readCheckpoint('vault-thieu'), isNull);
  });

  test('nonce liên kết: lưu, chống trùng và giới hạn 20 mục', () async {
    await metadata.rememberLinkNonce('vault-1', 'link-1', 'nonce-1');
    final raw = await storage.read(key: 'firebase_link_used_nonces_vault-1');
    expect(jsonDecode(raw!), <Object?>['link-1|nonce-1']);
    expect(await metadata.readUsedLinkNonces('vault-1'), <String>[
      'link-1|nonce-1',
    ]);

    for (var index = 0; index < 25; index++) {
      await metadata.rememberLinkNonce(
        'vault-1',
        'link-$index',
        'nonce-$index',
      );
    }
    final capped = await metadata.readUsedLinkNonces('vault-1');
    expect(capped.length, 20);
    expect(capped.first, 'link-24|nonce-24');
    expect(capped.last, 'link-5|nonce-5');
    expect(capped.toSet().length, 20);

    await metadata.rememberLinkNonce('vault-1', 'link-20', 'nonce-20');
    final moved = await metadata.readUsedLinkNonces('vault-1');
    expect(moved.length, 20);
    expect(moved.first, 'link-20|nonce-20');
    expect(moved.where((entry) => entry == 'link-20|nonce-20').length, 1);
    expect(await metadata.readUsedLinkNonces('vault-khac'), isEmpty);
  });

  test('nonce liên kết: dữ liệu cũ hỏng hoặc sai kiểu không làm lỗi', () async {
    await storage.write(
      key: 'firebase_link_used_nonces_vault-hong',
      value: 'khong-json',
    );
    expect(await metadata.readUsedLinkNonces('vault-hong'), isEmpty);

    await storage.write(
      key: 'firebase_link_used_nonces_vault-object',
      value: jsonEncode(<String, Object?>{'a': 'b'}),
    );
    expect(await metadata.readUsedLinkNonces('vault-object'), isEmpty);

    await storage.write(
      key: 'firebase_link_used_nonces_vault-mixed',
      value: jsonEncode(<Object?>['link-1|nonce-1', 2, null, 'link-2|nonce-2']),
    );
    expect(await metadata.readUsedLinkNonces('vault-mixed'), <String>[
      'link-1|nonce-1',
      'link-2|nonce-2',
    ]);
  });

  test('vault registry: ghi/đọc tròn vẹn và giữ nguyên khóa JSON', () async {
    final validKey = base64.encode(List<int>.generate(32, (index) => index));
    await metadata.rememberVault(
      uid: 'uid-1',
      vaultId: 'vault-1',
      keyBase64: validKey,
      keyVersion: 2,
      name: 'Nhà',
      updatedAt: 123,
      deviceCount: 2,
    );

    final raw = await storage.read(key: 'sync_vault_registry_uid-1');
    expect(raw, isNotNull);
    final decoded = jsonDecode(raw!) as Map<String, Object?>;
    expect(decoded['vault-1'], <String, Object?>{
      'key': validKey,
      'version': 2,
      'name': 'Nhà',
      'updatedAt': 123,
      'deviceCount': 2,
    });

    final registry = await metadata.readVaultRegistry('uid-1');
    final vault = registry['vault-1']!;
    expect(vault.vaultId, 'vault-1');
    expect(vault.keyBase64, validKey);
    expect(vault.keyVersion, 2);
    expect(vault.name, 'Nhà');
    expect(vault.updatedAt, 123);
    expect(vault.deviceCount, 2);
    expect(await metadata.readVaultRegistry('uid-khac'), isEmpty);
  });

  test(
    'vault registry: cập nhật một phần giữ trường cũ và xóa đúng vault',
    () async {
      final validKey = base64.encode(
        List<int>.generate(32, (index) => index + 1),
      );
      await metadata.rememberVault(
        uid: 'uid-1',
        vaultId: 'vault-1',
        keyBase64: validKey,
        keyVersion: 3,
        name: 'Cũ',
        updatedAt: 10,
        deviceCount: 4,
      );
      await metadata.rememberVault(
        uid: 'uid-1',
        vaultId: 'vault-1',
        name: 'Mới',
      );
      var registry = await metadata.readVaultRegistry('uid-1');
      var vault = registry['vault-1']!;
      expect(vault.keyBase64, validKey);
      expect(vault.keyVersion, 3);
      expect(vault.name, 'Mới');
      expect(vault.updatedAt, 10);
      expect(vault.deviceCount, 4);

      await metadata.rememberVault(
        uid: 'uid-1',
        vaultId: 'vault-2',
        name: 'Phụ',
      );
      await metadata.removeVaultFromRegistry('uid-1', 'vault-1');
      registry = await metadata.readVaultRegistry('uid-1');
      expect(registry.keys, <String>['vault-2']);
      expect(registry['vault-2']!.keyBase64, isNull);
      final raw = await storage.read(key: 'sync_vault_registry_uid-1');
      final decoded = jsonDecode(raw!) as Map<String, Object?>;
      expect(
        (decoded['vault-2']! as Map<String, Object?>).containsKey('key'),
        isFalse,
      );

      await metadata.removeVaultFromRegistry('uid-1', 'khong-co');
      expect((await metadata.readVaultRegistry('uid-1')).length, 1);

      await metadata.deleteVaultRegistry('uid-1');
      expect(await storage.read(key: 'sync_vault_registry_uid-1'), isNull);
      expect(await metadata.readVaultRegistry('uid-1'), isEmpty);
    },
  );

  test(
    'vault registry: tương thích dữ liệu cũ thiếu trường và khóa hỏng',
    () async {
      await storage.write(
        key: 'sync_vault_registry_uid-cu',
        value: jsonEncode(<String, Object?>{
          'vault-cu': <String, Object?>{'name': '  Cũ  ', 'version': 0},
          'vault-khong-ten': <String, Object?>{},
          'vault-sai-khoa': <String, Object?>{
            'key': 'khong-phai-base64',
            'version': '2',
          },
          'vault-khoa-ngan': <String, Object?>{
            'key': base64.encode(<int>[1, 2, 3]),
            'name': 42,
          },
          'vault-sai-kieu': <Object?>['bo-qua'],
        }),
      );
      final registry = await metadata.readVaultRegistry('uid-cu');
      expect(registry.keys.toSet(), <String>{
        'vault-cu',
        'vault-khong-ten',
        'vault-sai-khoa',
        'vault-khoa-ngan',
      });
      final old = registry['vault-cu']!;
      expect(old.name, 'Cũ');
      expect(old.keyBase64, isNull);
      expect(old.keyVersion, 0);
      expect(old.updatedAt, 0);
      expect(old.deviceCount, 0);
      final empty = registry['vault-khong-ten']!;
      expect(empty.name, '');
      expect(empty.keyVersion, 1);
      expect(empty.keyBase64, isNull);
      final badKey = registry['vault-sai-khoa']!;
      expect(badKey.keyBase64, isNull);
      expect(badKey.keyVersion, 1);
      expect(registry['vault-khoa-ngan']!.keyBase64, isNull);
      expect(registry['vault-khoa-ngan']!.name, '');

      await storage.write(
        key: 'sync_vault_registry_uid-hong',
        value: 'khong-json',
      );
      expect(await metadata.readVaultRegistry('uid-hong'), isEmpty);
      await storage.write(
        key: 'sync_vault_registry_uid-list',
        value: jsonEncode(<Object?>[1, 2]),
      );
      expect(await metadata.readVaultRegistry('uid-list'), isEmpty);
    },
  );

  test('trạng thái sync: ghi/đọc và giữ nguyên khóa JSON', () async {
    await metadata.writeState(
      state: FirebaseSyncState.synced,
      message: 'Đã đồng bộ',
      updatedAt: 999,
    );
    final raw = await local.readMeta('firebase_sync_state');
    expect(raw, isNotNull);
    final decoded = jsonDecode(raw!) as Map<String, Object?>;
    expect(decoded, <String, Object?>{
      'state': 'synced',
      'message': 'Đã đồng bộ',
      'updatedAt': 999,
    });

    final persisted = await metadata.readPersistedState();
    expect(persisted, isNotNull);
    expect(persisted!.state, FirebaseSyncState.synced);
    expect(persisted.message, 'Đã đồng bộ');

    await metadata.writeState(
      state: FirebaseSyncState.waitingForNetwork,
      message: null,
      updatedAt: 1000,
    );
    final noMessage = await metadata.readPersistedState();
    expect(noMessage!.state, FirebaseSyncState.waitingForNetwork);
    expect(noMessage.message, isNull);
  });

  test(
    'trạng thái sync: bỏ trạng thái tạm và đọc dữ liệu cũ an toàn',
    () async {
      for (final transient in const <String>['connecting', 'syncing']) {
        await local.writeMeta(
          'firebase_sync_state',
          jsonEncode(<String, Object?>{
            'state': transient,
            'message': 'tạm',
            'updatedAt': 1,
          }),
        );
        expect(await metadata.readPersistedState(), isNull);
      }

      await local.writeMeta(
        'firebase_sync_state',
        jsonEncode(<String, Object?>{
          'state': 'gia-tri-la',
          'message': 'Lỗi cũ',
        }),
      );
      final unknown = await metadata.readPersistedState();
      expect(unknown!.state, FirebaseSyncState.error);
      expect(unknown.message, 'Lỗi cũ');

      await local.writeMeta(
        'firebase_sync_state',
        jsonEncode(<String, Object?>{'state': 'synced', 'message': 123}),
      );
      final wrongMessage = await metadata.readPersistedState();
      expect(wrongMessage!.state, FirebaseSyncState.synced);
      expect(wrongMessage.message, isNull);

      await local.writeMeta('firebase_sync_state', 'khong-json');
      expect(await metadata.readPersistedState(), isNull);

      await local.writeMeta(
        'firebase_sync_state',
        jsonEncode(<String, Object?>{'state': 1}),
      );
      expect(await metadata.readPersistedState(), isNull);

      await local.deleteMeta('firebase_sync_state');
      expect(await metadata.readPersistedState(), isNull);
    },
  );

  test(
    'mốc thời gian sync và nhập Cloudflare: tương thích chuỗi millis cũ',
    () async {
      await metadata.writeLastSyncAt(1700000000123);
      expect(await local.readMeta('firebase_last_sync_at'), '1700000000123');
      expect(
        (await metadata.readLastSyncAt())!.millisecondsSinceEpoch,
        1700000000123,
      );

      await metadata.writeLegacyImportAt(1700000000456);
      expect(
        await local.readMeta('legacy_cloudflare_imported_at'),
        '1700000000456',
      );
      expect(
        (await metadata.readLegacyImportAt())!.millisecondsSinceEpoch,
        1700000000456,
      );

      await local.writeMeta('firebase_last_sync_at', 'sai');
      expect(await metadata.readLastSyncAt(), isNull);
      await local.deleteMeta('firebase_last_sync_at');
      expect(await metadata.readLastSyncAt(), isNull);
      await local.writeMeta('legacy_cloudflare_imported_at', '');
      expect(await metadata.readLegacyImportAt(), isNull);
    },
  );

  test('xóa metadata trạng thái không ảnh hưởng dữ liệu khác', () async {
    await metadata.writeState(
      state: FirebaseSyncState.synced,
      message: null,
      updatedAt: 1,
    );
    await metadata.writeLastSyncAt(2);
    await metadata.writeLegacyImportAt(3);
    await local.writeMeta('firebase_sync_checkpoint_vault-1', '{}');
    await local.writeMeta(FirebaseSyncLocalStore.activityMetaKey, '[]');

    await metadata.deleteSyncStateMetadata();

    expect(await local.readMeta('firebase_sync_state'), isNull);
    expect(await local.readMeta('firebase_last_sync_at'), isNull);
    expect(await local.readMeta('legacy_cloudflare_imported_at'), isNull);
    expect(await local.readMeta('firebase_sync_checkpoint_vault-1'), '{}');
    expect(await local.readMeta(FirebaseSyncLocalStore.activityMetaKey), '[]');
  });
}
