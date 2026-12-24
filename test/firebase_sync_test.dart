import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/core/local_data_change_notifier.dart';
import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/features/events/data/event_repository.dart';
import 'package:vietnamese_calendar_premium/features/events/data/reminder_scheduler.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/data/firebase_client_config.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/data/legacy_cloudflare_importer.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/data/sync_engine.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/domain/firebase_sync_models.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/domain/firebase_sync_remote.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/domain/record_crypto.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/domain/record_merge.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/domain/recovery_key.dart';
import 'package:vietnamese_calendar_premium/features/firebase_sync/presentation/firebase_sync_auto_sync.dart';
import 'package:vietnamese_calendar_premium/features/notes/data/notes_repository.dart';
import 'package:vietnamese_calendar_premium/features/notes/domain/note_item.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/data/prayer_repository.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/domain/prayer_article.dart';
import 'package:vietnamese_calendar_premium/features/settings/data/backup_service.dart';
import 'package:vietnamese_calendar_premium/features/settings/domain/app_settings.dart';
import 'package:vietnamese_calendar_premium/features/settings/presentation/settings_controller.dart';
import 'package:vietnamese_calendar_premium/features/sync/data/sync_service.dart';

const String _uid = 'firebase-uid-1';
const String _eventId = 'event-1';

class _FakeFirebaseError implements Exception {
  const _FakeFirebaseError(this.code);

  final String code;

  @override
  String toString() => code;
}

class _FakeAccountGateway implements GoogleAccountGateway {
  _FakeAccountGateway();

  FirebaseSyncAccount? account;
  FirebaseSyncAccount? nextSignInResult = const FirebaseSyncAccount(
    uid: _uid,
    email: 'nguoi.dung@example.com',
    displayName: 'Người dùng',
  );
  Object? nextError;
  int signInCalls = 0;
  int deleteAccountCalls = 0;
  int reauthenticateCalls = 0;
  bool reauthenticateResult = true;
  Object? nextReauthenticateError;
  bool signOutDuringReauthenticate = false;
  Object? nextDeleteAccountError;

  @override
  bool get isConfigured => true;

  @override
  Future<FirebaseSyncAccount?> currentAccount() async {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
    return account;
  }

  @override
  Future<FirebaseSyncAccount?> signInWithGoogle() async {
    signInCalls += 1;
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
    account = nextSignInResult;
    return account;
  }

  @override
  Future<void> signOut() async {
    account = null;
  }

  @override
  Future<bool> reauthenticateWithGoogle() async {
    reauthenticateCalls += 1;
    final error = nextReauthenticateError;
    if (error != null) {
      nextReauthenticateError = null;
      throw error;
    }
    if (signOutDuringReauthenticate) {
      account = null;
      return true;
    }
    return reauthenticateResult;
  }

  @override
  Future<void> deleteAccount() async {
    deleteAccountCalls += 1;
    final error = nextDeleteAccountError ?? nextError;
    if (error != null) {
      if (nextDeleteAccountError != null &&
          identical(error, nextDeleteAccountError)) {
        nextDeleteAccountError = null;
      } else {
        nextError = null;
      }
      throw error;
    }
    account = null;
  }
}

class _FakeSyncRemote implements FirebaseSyncRemote {
  final Map<String, SyncVaultInfo> vaults = <String, SyncVaultInfo>{};
  final Map<String, Map<String, SyncDeviceInfo>> devices =
      <String, Map<String, SyncDeviceInfo>>{};
  final Map<String, Map<String, SyncRemoteRecord>> records =
      <String, Map<String, SyncRemoteRecord>>{};
  final Map<String, Map<String, int>> syncMetadata =
      <String, Map<String, int>>{};
  final Map<String, Map<String, int>> syncMetadataUpdatedAt =
      <String, Map<String, int>>{};
  final Map<String, Map<String, SyncLinkInfo>> links =
      <String, Map<String, SyncLinkInfo>>{};
  int putCalls = 0;
  int deleteUserDataCalls = 0;
  int deleteVaultCalls = 0;
  int readRecordsCalls = 0;
  int readRecordsSinceCalls = 0;
  int readRecordCalls = 0;
  final List<int> readRecordsSinceValues = <int>[];
  bool offline = false;
  Object? nextError;
  String? failOnOperation;
  int failOnOccurrence = 1;
  int _failSeen = 0;
  Object failError = const _FakeFirebaseError('unavailable');

  void failOn(String operation, {int occurrence = 1}) {
    failOnOperation = operation;
    failOnOccurrence = occurrence;
    _failSeen = 0;
  }

  String vaultKey(String uid, String vaultId) => '$uid/$vaultId';

  void _check() {
    if (offline) throw const _FakeFirebaseError('unavailable');
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  void _maybeFail(String operation) {
    if (failOnOperation != operation) return;
    _failSeen += 1;
    if (_failSeen < failOnOccurrence) return;
    failOnOperation = null;
    _failSeen = 0;
    throw failError;
  }

  @override
  Future<List<String>> listVaultIds(String uid) async {
    _check();
    final prefix = '$uid/';
    return vaults.keys
        .where((key) => key.startsWith(prefix))
        .map((key) => key.substring(prefix.length))
        .toList(growable: false);
  }

  @override
  Future<SyncVaultInfo?> readVault(String uid, String vaultId) async {
    _check();
    return vaults[vaultKey(uid, vaultId)];
  }

  @override
  Future<void> writeVault(
    String uid,
    String vaultId,
    SyncVaultInfo vault,
  ) async {
    _check();
    _maybeFail('writeVault');
    vaults[vaultKey(uid, vaultId)] = vault;
  }

  @override
  Future<void> deleteVault(String uid, String vaultId) async {
    deleteVaultCalls += 1;
    _check();
    _maybeFail('deleteVault');
    final key = vaultKey(uid, vaultId);
    vaults.remove(key);
    devices.remove(key);
    records.remove(key);
    syncMetadata.remove(key);
    syncMetadataUpdatedAt.remove(key);
    links.remove(key);
  }

  @override
  Future<SyncDeviceInfo?> readDevice(
    String uid,
    String vaultId,
    String deviceId,
  ) async {
    _check();
    return devices[vaultKey(uid, vaultId)]?[deviceId];
  }

  @override
  Future<List<SyncDeviceInfo>> readDevices(String uid, String vaultId) async {
    _check();
    final bucket = devices[vaultKey(uid, vaultId)];
    if (bucket == null) return const <SyncDeviceInfo>[];
    return bucket.values.toList(growable: false);
  }

  @override
  Future<void> writeDevice(
    String uid,
    String vaultId,
    SyncDeviceInfo device,
  ) async {
    _check();
    _maybeFail('writeDevice');
    devices.putIfAbsent(
      vaultKey(uid, vaultId),
      () => <String, SyncDeviceInfo>{},
    )[device.deviceId] = device;
  }

  @override
  Future<List<SyncRemoteRecord>> readRecords(String uid, String vaultId) async {
    readRecordsCalls += 1;
    _check();
    final bucket = records[vaultKey(uid, vaultId)];
    if (bucket == null) return const <SyncRemoteRecord>[];
    return bucket.values.toList(growable: false);
  }

  @override
  Future<List<SyncRemoteRecord>> readRecordsSince(
    String uid,
    String vaultId, {
    required int updatedAtOrAfter,
  }) async {
    readRecordsSinceCalls += 1;
    readRecordsSinceValues.add(updatedAtOrAfter);
    _check();
    final bucket = records[vaultKey(uid, vaultId)];
    if (bucket == null) return const <SyncRemoteRecord>[];
    return bucket.values
        .where((record) => record.updatedAt >= updatedAtOrAfter)
        .toList(growable: false);
  }

  @override
  Future<SyncRemoteRecord?> readRecord(
    String uid,
    String vaultId,
    String recordId,
  ) async {
    readRecordCalls += 1;
    _check();
    return records[vaultKey(uid, vaultId)]?[recordId];
  }

  @override
  Future<SyncWriteOutcome> putRecord(
    String uid,
    String vaultId,
    SyncRemoteRecord record, {
    required int expectedRevision,
  }) async {
    putCalls += 1;
    _check();
    _maybeFail('putRecord');
    final bucket = records.putIfAbsent(
      vaultKey(uid, vaultId),
      () => <String, SyncRemoteRecord>{},
    );
    final existing = bucket[record.recordId];
    if (expectedRevision == 0) {
      if (existing != null) return SyncWriteOutcome.conflict(existing);
    } else if (existing == null || existing.revision != expectedRevision) {
      return SyncWriteOutcome.conflict(existing);
    }
    bucket[record.recordId] = record;
    return SyncWriteOutcome.written(record.revision);
  }

  @override
  Future<void> writeSyncMetadata(
    String uid,
    String vaultId,
    String deviceId, {
    required int lastRevision,
    required int updatedAt,
  }) async {
    _check();
    final key = vaultKey(uid, vaultId);
    syncMetadata.putIfAbsent(key, () => <String, int>{})[deviceId] =
        lastRevision;
    syncMetadataUpdatedAt.putIfAbsent(key, () => <String, int>{})[deviceId] =
        updatedAt;
  }

  @override
  Future<List<SyncDeviceSyncMetadata>> readSyncMetadata(
    String uid,
    String vaultId,
  ) async {
    _check();
    final key = vaultKey(uid, vaultId);
    final revisions = syncMetadata[key] ?? const <String, int>{};
    final timestamps = syncMetadataUpdatedAt[key] ?? const <String, int>{};
    return <SyncDeviceSyncMetadata>[
      for (final entry in revisions.entries)
        SyncDeviceSyncMetadata(
          deviceId: entry.key,
          lastRevision: entry.value,
          updatedAt: timestamps[entry.key] ?? 0,
        ),
    ];
  }

  @override
  Future<void> writeLink(String uid, String vaultId, SyncLinkInfo link) async {
    _check();
    links.putIfAbsent(
      vaultKey(uid, vaultId),
      () => <String, SyncLinkInfo>{},
    )[link.linkId] = link;
  }

  @override
  Future<SyncLinkInfo?> readLink(
    String uid,
    String vaultId,
    String linkId,
  ) async {
    _check();
    return links[vaultKey(uid, vaultId)]?[linkId];
  }

  @override
  Future<List<SyncLinkInfo>> readLinks(String uid, String vaultId) async {
    _check();
    final bucket = links[vaultKey(uid, vaultId)];
    if (bucket == null) return const <SyncLinkInfo>[];
    return bucket.values.toList(growable: false);
  }

  @override
  Future<SyncLinkClaimOutcome> claimLinkJoin(
    String uid,
    String normalizedCode,
    List<SyncLinkCandidate> candidates, {
    required String joinerDeviceId,
    required String joinerDeviceName,
    required String joinerIdentityPublicKey,
    required String joinerExchangePublicKey,
    required String challenge,
    required int now,
  }) async {
    _check();
    final active = <_FakeActiveLink>[];
    for (final candidate in candidates) {
      final key = vaultKey(uid, candidate.vaultId);
      final link = links[key]?[candidate.linkId];
      if (link == null) continue;
      if (link.usedAt == null &&
          link.approvedAt == null &&
          link.expiresAt >= now &&
          link.attemptsLeft > 0 &&
          link.joinerDeviceId == null) {
        active.add(_FakeActiveLink(vaultId: candidate.vaultId, link: link));
      }
    }
    for (final entry in active) {
      if (hashFirebaseLinkCode(entry.link.linkId, normalizedCode) ==
          entry.link.codeHash) {
        final updated = entry.link.copyWith(
          attemptsLeft: entry.link.attemptsLeft - 1,
          joinerDeviceId: joinerDeviceId,
          joinerDeviceName: joinerDeviceName,
          joinerIdentityPublicKey: joinerIdentityPublicKey,
          joinerExchangePublicKey: joinerExchangePublicKey,
          challenge: challenge,
          revision: entry.link.revision + 1,
        );
        links.putIfAbsent(
          vaultKey(uid, entry.vaultId),
          () => <String, SyncLinkInfo>{},
        )[entry.link.linkId] = updated;
        return SyncLinkClaimOutcome(
          matched: true,
          vaultId: entry.vaultId,
          link: updated,
        );
      }
    }
    for (final entry in active) {
      links.putIfAbsent(
        vaultKey(uid, entry.vaultId),
        () => <String, SyncLinkInfo>{},
      )[entry.link.linkId] = entry.link.copyWith(
        attemptsLeft: entry.link.attemptsLeft - 1,
        revision: entry.link.revision + 1,
      );
    }
    return const SyncLinkClaimOutcome(matched: false);
  }

  @override
  Future<SyncLinkUpdateOutcome> updateLink(
    String uid,
    String vaultId,
    SyncLinkInfo link, {
    required int expectedRevision,
  }) async {
    _check();
    final key = vaultKey(uid, vaultId);
    final current = links[key]?[link.linkId];
    if (current == null) {
      return const SyncLinkUpdateOutcome(written: false);
    }
    if (current.revision != expectedRevision) {
      return SyncLinkUpdateOutcome(written: false, current: current);
    }
    links.putIfAbsent(key, () => <String, SyncLinkInfo>{})[link.linkId] = link;
    return SyncLinkUpdateOutcome(written: true, current: link);
  }

  @override
  Future<SyncLinkUpdateOutcome> consumeLink(
    String uid,
    String vaultId,
    String linkId, {
    required int expectedRevision,
    required String joinerDeviceId,
    required int usedAt,
  }) async {
    _check();
    final key = vaultKey(uid, vaultId);
    final current = links[key]?[linkId];
    if (current == null) {
      return const SyncLinkUpdateOutcome(written: false);
    }
    if (current.revision != expectedRevision ||
        current.usedAt != null ||
        current.approvedAt == null ||
        current.joinerDeviceId != joinerDeviceId) {
      return SyncLinkUpdateOutcome(written: false, current: current);
    }
    final updated = current.copyWith(
      usedAt: usedAt,
      revision: current.revision + 1,
    );
    links.putIfAbsent(key, () => <String, SyncLinkInfo>{})[linkId] = updated;
    return SyncLinkUpdateOutcome(written: true, current: updated);
  }

  @override
  Future<void> deleteUserData(String uid) async {
    _check();
    deleteUserDataCalls += 1;
    final prefix = '$uid/';
    vaults.removeWhere((key, _) => key.startsWith(prefix));
    devices.removeWhere((key, _) => key.startsWith(prefix));
    records.removeWhere((key, _) => key.startsWith(prefix));
    syncMetadata.removeWhere((key, _) => key.startsWith(prefix));
    syncMetadataUpdatedAt.removeWhere((key, _) => key.startsWith(prefix));
    links.removeWhere((key, _) => key.startsWith(prefix));
  }
}

class _FakeActiveLink {
  const _FakeActiveLink({required this.vaultId, required this.link});

  final String vaultId;
  final SyncLinkInfo link;
}

class _FakeSettingsStore implements SyncSettingsStore {
  _FakeSettingsStore() : values = _defaultSettings();

  static Map<String, Object?> _defaultSettings() => <String, Object?>{
        'themeMode': 'system',
        'fontScale': 1.0,
        'notificationsEnabled': true,
        'weatherEnabled': true,
        'weatherAutoLocation': false,
        'weatherLatitude': 21.0278,
        'weatherLongitude': 105.8342,
        'weatherLocationName': 'Hà Nội',
      };

  Map<String, Object?> values;

  @override
  Future<Map<String, Object?>> readSettings() async =>
      Map<String, Object?>.from(values);

  @override
  Future<void> writeSettings(Map<String, Object?> next) async {
    values = Map<String, Object?>.from(next);
  }
}

class _FakeLegacySource implements LegacyVaultSource {
  Map<String, Object?>? payload;
  int calls = 0;

  @override
  Future<Map<String, Object?>?> fetchPayload() async {
    calls += 1;
    return payload;
  }
}

class _TestDevice {
  _TestDevice({
    required this.directory,
    required this.db,
    required this.events,
    required this.notes,
    required this.prayers,
    required this.backup,
    required this.storage,
    required this.settings,
    required this.gateway,
    required this.engine,
  });

  final Directory directory;
  final AppDatabase db;
  final EventRepository events;
  final NotesRepository notes;
  final PrayerRepository prayers;
  final BackupService backup;
  final InMemoryKeyValueStore storage;
  final _FakeSettingsStore settings;
  final _FakeAccountGateway gateway;
  final FirebaseSyncEngine engine;

  Future<void> close() async {
    await db.close();
    try {
      directory.deleteSync(recursive: true);
    } catch (_) {
      // Không quan trọng trong test.
    }
  }
}

int _deviceSeed = 0;

const FirebaseClientConfig _config = FirebaseClientConfig(
  projectId: 'lich-viet-test',
  apiKey: 'api-key-test',
  appId: 'app-id-test',
  messagingSenderId: 'sender-test',
);

Future<_TestDevice> createDevice(
  _FakeSyncRemote remote, {
  String? uid,
  InMemoryKeyValueStore? storage,
  _FakeSettingsStore? settings,
  _FakeAccountGateway? gateway,
  FirebaseClientConfig config = _config,
  DateTime Function()? clock,
}) async {
  final directory = Directory.systemTemp.createTempSync(
    'lichviet_firebase_sync_',
  );
  final db = AppDatabase(
    databasePath: p.join(directory.path, 'device.db'),
    databaseFactoryOverride: databaseFactoryFfi,
  );
  final events = EventRepository(db);
  final notes = NotesRepository(db);
  final prayers = PrayerRepository(db);
  final backup = BackupService(db, events, notes);
  final store = storage ?? InMemoryKeyValueStore();
  final settingsStore = settings ?? _FakeSettingsStore();
  final accountGateway = gateway ?? _FakeAccountGateway();
  if (uid != null && accountGateway.account == null) {
    accountGateway.account = const FirebaseSyncAccount(
      uid: _uid,
      email: 'nguoi.dung@example.com',
      displayName: 'Người dùng',
    );
  }
  _deviceSeed += 1;
  final engine = FirebaseSyncEngine(
    database: db,
    storage: store,
    auth: accountGateway,
    remote: remote,
    settingsStore: settingsStore,
    config: config,
    random: Random(_deviceSeed * 7919),
    clock: clock,
  );
  return _TestDevice(
    directory: directory,
    db: db,
    events: events,
    notes: notes,
    prayers: prayers,
    backup: backup,
    storage: store,
    settings: settingsStore,
    gateway: accountGateway,
    engine: engine,
  );
}

Future<void> shareVaultIdentity(_TestDevice from, _TestDevice to) async {
  for (final key in const <String>[
    'sync_vault_id',
    'sync_vault_key',
    'sync_vault_key_version',
  ]) {
    final value = await from.storage.read(key: key);
    if (value != null) await to.storage.write(key: key, value: value);
  }
}

AppEvent buildEvent({String id = _eventId, String title = 'Giỗ bà'}) {
  final now = DateTime(2024, 5, 12);
  return AppEvent(
    id: id,
    title: title,
    description: 'Gia đình sum họp',
    kind: EventKind.deathAnniversary,
    calendarType: CalendarType.lunar,
    lunarDay: 10,
    lunarMonth: 3,
    lunarYear: 2024,
    repeatYearly: true,
    category: EventCategory.memorial,
    reminderMinutesBefore: 1440,
    timeMinutes: 480,
    createdAt: now,
    updatedAt: now,
    source: EventSource.personal,
  );
}

NoteItem buildNote({String content = 'Chuẩn bị lễ cúng rằm'}) {
  final now = DateTime(2024, 5, 12);
  return NoteItem(
    id: 'note-1',
    title: 'Việc cần làm',
    content: content,
    createdAt: now,
    updatedAt: now,
  );
}

const String _prayerId = 'personal_1';

PrayerArticle buildPersonalPrayer({
  String id = _prayerId,
  String title = 'Văn khấn riêng cho gia đình',
  String prayerText = 'Nam mô A Di Đà Phật. Cúi xin gia tiên chứng giám.',
}) {
  return PrayerArticle(
    id: id,
    title: title,
    category: 'Gia tiên',
    occasion: 'Ngày thường',
    tradition: 'Việt Nam',
    intro: 'Bài riêng của người dùng.',
    offeringGuide: 'Hương, hoa, trà quả tùy tâm.',
    prayerText: prayerText,
    explanation: 'Nội dung tham khảo, không bắt buộc.',
    sourceReferences: const <PrayerSourceReference>[
      PrayerSourceReference(
        title: 'Người dùng tự soạn',
        note: 'Bài riêng lưu trên thiết bị, chưa có nguồn tham khảo đối chiếu.',
      ),
    ],
    editorialStatus: PrayerEditorialStatus.own,
    licenseStatus: PrayerLicenseStatus.ownContent,
    version: '1.0',
    isPersonal: true,
  );
}

SyncPlainRecord eventPlain({String title = 'Giỗ bà'}) {
  return SyncPlainRecord(
    recordId: SyncRecordTypes.recordIdFor(SyncRecordTypes.event, _eventId),
    recordType: SyncRecordTypes.event,
    entityId: _eventId,
    fields: <String, Object?>{
      'id': _eventId,
      'title': title,
      'description': 'Gia đình sum họp',
      'kind': 'deathAnniversary',
      'calendar_type': 'lunar',
      'solar_date': null,
      'lunar_day': 10,
      'lunar_month': 3,
      'lunar_year': 2024,
      'lunar_leap': 0,
      'repeat_yearly': 1,
      'leap_policy': 'regular',
      'category': 'memorial',
      'reminder_minutes_before': 1440,
      'time_minutes': 480,
      'created_at': 1715472000000,
      'updated_at': 1715472000000,
      'deleted_at': null,
      'source': 'personal',
    },
  );
}

SyncRemoteRecord _remoteWith(
  SyncRemoteRecord base, {
  String? recordId,
  String? recordType,
  int? revision,
  int? updatedAt,
  int? schemaVersion,
  String? cryptoVersion,
  int? deletedAt,
  bool overrideDeletedAt = false,
}) {
  return SyncRemoteRecord(
    recordId: recordId ?? base.recordId,
    recordType: recordType ?? base.recordType,
    revision: revision ?? base.revision,
    updatedAt: updatedAt ?? base.updatedAt,
    deviceId: base.deviceId,
    deletedAt: overrideDeletedAt ? deletedAt : base.deletedAt,
    schemaVersion: schemaVersion ?? base.schemaVersion,
    cryptoVersion: cryptoVersion ?? base.cryptoVersion,
    ciphertext: base.ciphertext,
    nonce: base.nonce,
    uuid: base.uuid,
  );
}

Future<FirebaseSyncStatus> _syncUntilRejection(
  FirebaseSyncEngine engine, {
  required int previousCount,
}) async {
  var result = await engine.sync();
  for (var index = 0;
      index < 12 && (await engine.recentRejections()).length <= previousCount;
      index++) {
    result = await engine.sync();
  }
  return result;
}

class _ScriptedAutoSyncEngine extends FirebaseSyncEngine {
  _ScriptedAutoSyncEngine()
      : super(
          database: AppDatabase(
            databasePath: ':memory:',
            databaseFactoryOverride: databaseFactoryFfi,
          ),
          storage: InMemoryKeyValueStore(),
          auth: _FakeAccountGateway(),
          remote: _FakeSyncRemote(),
          settingsStore: _FakeSettingsStore(),
          config: _config,
        );

  bool configured = true;
  String? uid = _uid;
  FirebaseSyncState? nextState;
  FirebaseSyncState? constantState;
  int syncCalls = 0;
  int activeSyncs = 0;
  int maxActiveSyncs = 0;
  Completer<void>? gate;

  @override
  bool get isConfigured => configured;

  @override
  Future<FirebaseSyncStatus> status() async {
    return FirebaseSyncStatus(
      state: !configured
          ? FirebaseSyncState.notConfigured
          : (uid == null
              ? FirebaseSyncState.notSignedIn
              : FirebaseSyncState.signedIn),
      configured: configured,
      uid: uid,
    );
  }

  @override
  Future<FirebaseSyncStatus> sync() async {
    syncCalls += 1;
    activeSyncs += 1;
    if (activeSyncs > maxActiveSyncs) maxActiveSyncs = activeSyncs;
    try {
      final currentGate = gate;
      if (currentGate != null) {
        gate = null;
        await currentGate.future;
      }
      final state = constantState ?? nextState ?? FirebaseSyncState.synced;
      if (constantState == null) nextState = null;
      return FirebaseSyncStatus(
        state: state,
        configured: configured,
        uid: uid,
        message: state == FirebaseSyncState.authError
            ? 'Phiên đăng nhập Firebase không còn hợp lệ. Hãy đăng nhập lại bằng Google.'
            : null,
      );
    } finally {
      activeSyncs -= 1;
    }
  }
}

class _NoopReminderNotifications extends ReminderNotificationGateway {
  const _NoopReminderNotifications();

  @override
  Future<void> init() async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> scheduleEvent({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {}
}

Future<_ScriptedAutoSyncEngine> pumpAutoSyncWidget(
  WidgetTester tester, {
  bool configured = true,
  String? uid = _uid,
}) async {
  final engine = _ScriptedAutoSyncEngine()
    ..configured = configured
    ..uid = uid;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        firebaseSyncEngineProvider.overrideWithValue(engine),
      ],
      child: const FirebaseSyncAutoSync(
        child: SizedBox(key: ValueKey<String>('auto-sync-child')),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return engine;
}

Future<void> disposeAutoSync(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'theme_mode': 'light',
      'font_scale': 1.0,
      'weather_enabled': false,
      'notifications_enabled': false,
    });
  });

  test(
    'mã hóa bản ghi: sai khóa, sửa bản mã, đổi vị trí đều bị từ chối',
    () async {
      final key = List<int>.generate(32, (index) => index);
      final crypto = SyncRecordCrypto(vaultKeyBytes: key, random: Random(11));
      final plain = eventPlain();
      final record = await crypto.encryptRecord(
        vaultId: 'vault-1',
        record: plain,
        revision: 1,
        updatedAt: 1000,
        deviceId: 'device-a',
      );

      expect(record.ciphertext.contains('Giỗ'), isFalse);
      expect(record.nonce.isNotEmpty, isTrue);
      expect(record.deletedAt, isNull);
      expect(record.schemaVersion, firebaseSyncSchemaVersion);
      expect(record.cryptoVersion, firebaseSyncCryptoVersion);

      final decrypted = await crypto.decryptRecord(
        vaultId: 'vault-1',
        record: record,
      );
      expect(syncFieldsEqual(decrypted.fields, plain.fields), isTrue);

      final wrongKey = SyncRecordCrypto(
        vaultKeyBytes: List<int>.generate(32, (index) => index + 1),
      );
      await expectLater(
        wrongKey.decryptRecord(vaultId: 'vault-1', record: record),
        throwsA(isA<SyncCryptoException>()),
      );

      final bytes = base64.decode(record.ciphertext);
      bytes[0] = bytes[0] ^ 0xff;
      final tampered = SyncRemoteRecord(
        recordId: record.recordId,
        recordType: record.recordType,
        revision: record.revision,
        updatedAt: record.updatedAt,
        deviceId: record.deviceId,
        deletedAt: record.deletedAt,
        schemaVersion: record.schemaVersion,
        cryptoVersion: record.cryptoVersion,
        ciphertext: base64.encode(bytes),
        nonce: record.nonce,
      );
      await expectLater(
        crypto.decryptRecord(vaultId: 'vault-1', record: tampered),
        throwsA(isA<SyncCryptoException>()),
      );

      final moved = SyncRemoteRecord(
        recordId: 'event-khac',
        recordType: record.recordType,
        revision: record.revision,
        updatedAt: record.updatedAt,
        deviceId: record.deviceId,
        deletedAt: record.deletedAt,
        schemaVersion: record.schemaVersion,
        cryptoVersion: record.cryptoVersion,
        ciphertext: record.ciphertext,
        nonce: record.nonce,
      );
      await expectLater(
        crypto.decryptRecord(vaultId: 'vault-1', record: moved),
        throwsA(isA<SyncCryptoException>()),
      );

      await expectLater(
        crypto.decryptRecord(vaultId: 'vault-khac', record: record),
        throwsA(isA<SyncCryptoException>()),
      );

      final badVersion = SyncRemoteRecord(
        recordId: record.recordId,
        recordType: record.recordType,
        revision: record.revision,
        updatedAt: record.updatedAt,
        deviceId: record.deviceId,
        deletedAt: record.deletedAt,
        schemaVersion: record.schemaVersion,
        cryptoVersion: 'khong-ho-tro',
        ciphertext: record.ciphertext,
        nonce: record.nonce,
      );
      await expectLater(
        crypto.decryptRecord(vaultId: 'vault-1', record: badVersion),
        throwsA(isA<SyncCryptoException>()),
      );
    },
  );

  test(
    'mã hóa XChaCha20-Poly1305 và metadata UUID/tombstone của record',
    () async {
      final key = List<int>.generate(32, (index) => index + 7);
      final crypto = SyncRecordCrypto(
        vaultKeyBytes: key,
        random: Random(21),
        cryptoVersion: firebaseSyncCryptoVersionXChaCha20,
      );
      final plain = eventPlain();
      final record = await crypto.encryptRecord(
        vaultId: 'vault-1',
        record: plain,
        revision: 2,
        updatedAt: 2000,
        deviceId: 'device-a',
      );
      expect(record.cryptoVersion, firebaseSyncCryptoVersionXChaCha20);
      expect(base64.decode(record.nonce).length, 24);
      expect(
        record.uuid,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );
      expect(record.uuid, syncRecordUuid(record.recordId));
      expect(record.tombstone, 0);

      final decrypted = await crypto.decryptRecord(
        vaultId: 'vault-1',
        record: record,
      );
      expect(syncFieldsEqual(decrypted.fields, plain.fields), isTrue);
      expect(decrypted.uuid, record.uuid);

      final aesCrypto = SyncRecordCrypto(
        vaultKeyBytes: key,
        random: Random(22),
      );
      expect(
        syncFieldsEqual(
          (await aesCrypto.decryptRecord(
            vaultId: 'vault-1',
            record: record,
          ))
              .fields,
          plain.fields,
        ),
        isTrue,
      );

      final map = record.toMap();
      expect(map['uuid'], record.uuid);
      expect(map['tombstone'], 0);
      expect(map['cryptoVersion'], firebaseSyncCryptoVersionXChaCha20);
      final fromMap = SyncRemoteRecord.fromMap(record.recordId, map);
      expect(fromMap.uuid, record.uuid);
      expect(fromMap.tombstone, 0);
      expect(fromMap.revision, 2);
      expect(fromMap.ciphertext, record.ciphertext);

      final tombstonePlain = plain.withFields(<String, Object?>{
        ...plain.fields,
        'deleted_at': 12345,
      });
      final tombstoneRecord = await crypto.encryptRecord(
        vaultId: 'vault-1',
        record: tombstonePlain,
        revision: 3,
        updatedAt: 2001,
        deviceId: 'device-a',
      );
      expect(tombstoneRecord.deletedAt, 12345);
      expect(tombstoneRecord.tombstone, 1);
      expect(tombstoneRecord.toMap()['tombstone'], 1);

      final tamperedBytes = base64.decode(record.ciphertext);
      tamperedBytes[0] = tamperedBytes[0] ^ 0xff;
      final tampered = SyncRemoteRecord(
        recordId: record.recordId,
        recordType: record.recordType,
        revision: record.revision,
        updatedAt: record.updatedAt,
        deviceId: record.deviceId,
        deletedAt: record.deletedAt,
        schemaVersion: record.schemaVersion,
        cryptoVersion: record.cryptoVersion,
        ciphertext: base64.encode(tamperedBytes),
        nonce: record.nonce,
      );
      await expectLater(
        crypto.decryptRecord(vaultId: 'vault-1', record: tampered),
        throwsA(isA<SyncCryptoException>()),
      );
    },
  );

  test(
    'AAD v2 ràng buộc vaultId, recordType, recordId, schemaVersion, cryptoVersion, revision và deletedAt',
    () async {
      final key = List<int>.generate(32, (index) => index + 3);
      final crypto = SyncRecordCrypto(vaultKeyBytes: key, random: Random(41));
      final plain = eventPlain();
      final record = await crypto.encryptRecord(
        vaultId: 'vault-1',
        record: plain,
        revision: 2,
        updatedAt: 1000,
        deviceId: 'device-a',
      );
      expect(record.cryptoVersion, firebaseSyncCryptoVersionAesGcmV2);
      expect(record.cryptoVersion, firebaseSyncCryptoVersion);
      expect(
        SyncRecordCrypto.isCurrentCryptoVersion(record.cryptoVersion),
        isTrue,
      );
      expect(
        SyncRecordCrypto.isLegacyCryptoVersion(record.cryptoVersion),
        isFalse,
      );
      final decrypted = await crypto.decryptRecord(
        vaultId: 'vault-1',
        record: record,
      );
      expect(syncFieldsEqual(decrypted.fields, plain.fields), isTrue);

      Future<void> rejected(SyncRemoteRecord tampered) async {
        await expectLater(
          crypto.decryptRecord(vaultId: 'vault-1', record: tampered),
          throwsA(isA<SyncCryptoException>()),
        );
      }

      await rejected(_remoteWith(record, revision: 3));
      await rejected(
        _remoteWith(record, recordType: SyncRecordTypes.note),
      );
      await rejected(
        _remoteWith(
          record,
          recordId: SyncRecordTypes.recordIdFor(
            SyncRecordTypes.event,
            'event-2',
          ),
        ),
      );
      await rejected(_remoteWith(record, schemaVersion: 2));
      await rejected(
        _remoteWith(
          record,
          cryptoVersion: firebaseSyncCryptoVersionAesGcmV1,
        ),
      );
      await rejected(
        _remoteWith(record, deletedAt: 12345, overrideDeletedAt: true),
      );
      await expectLater(
        crypto.decryptRecord(vaultId: 'vault-2', record: record),
        throwsA(isA<SyncCryptoException>()),
      );

      final tombstonePlain = plain.withFields(<String, Object?>{
        ...plain.fields,
        'deleted_at': 12345,
      });
      final tombstone = await crypto.encryptRecord(
        vaultId: 'vault-1',
        record: tombstonePlain,
        revision: 3,
        updatedAt: 1100,
        deviceId: 'device-a',
      );
      expect(tombstone.deletedAt, 12345);
      expect(
        syncFieldsEqual(
          (await crypto.decryptRecord(vaultId: 'vault-1', record: tombstone))
              .fields,
          tombstonePlain.fields,
        ),
        isTrue,
      );
      await rejected(
        _remoteWith(tombstone, deletedAt: 12346, overrideDeletedAt: true),
      );
      await rejected(
        _remoteWith(tombstone, deletedAt: null, overrideDeletedAt: true),
      );
    },
  );

  test('bản ghi AAD v1 cũ vẫn đọc được, giữ tương thích dữ liệu cũ', () async {
    final key = List<int>.generate(32, (index) => index + 5);
    final plain = eventPlain();
    final legacy = SyncRecordCrypto(
      vaultKeyBytes: key,
      random: Random(51),
      cryptoVersion: firebaseSyncCryptoVersionAesGcmV1,
    );
    final record = await legacy.encryptRecord(
      vaultId: 'vault-1',
      record: plain,
      revision: 2,
      updatedAt: 1000,
      deviceId: 'device-a',
    );
    expect(record.cryptoVersion, 'aes-256-gcm-v1');
    expect(
        SyncRecordCrypto.isLegacyCryptoVersion(record.cryptoVersion), isTrue);
    final current = SyncRecordCrypto(vaultKeyBytes: key, random: Random(52));
    final decrypted = await current.decryptRecord(
      vaultId: 'vault-1',
      record: record,
    );
    expect(syncFieldsEqual(decrypted.fields, plain.fields), isTrue);
    await expectLater(
      current.decryptRecord(vaultId: 'vault-khac', record: record),
      throwsA(isA<SyncCryptoException>()),
    );
    await expectLater(
      current.decryptRecord(
        vaultId: 'vault-1',
        record: _remoteWith(
          record,
          recordId: SyncRecordTypes.recordIdFor(
            SyncRecordTypes.event,
            'event-2',
          ),
        ),
      ),
      throwsA(isA<SyncCryptoException>()),
    );
    // Bản ghi AAD v1 chưa ràng buộc revision; lần cập nhật/xoay khóa sau sẽ
    // mã hóa lại bằng AAD v2 (ràng buộc revision và mọi metadata khác).
    final bumped = await current.decryptRecord(
      vaultId: 'vault-1',
      record: _remoteWith(record, revision: 9),
    );
    expect(syncFieldsEqual(bumped.fields, plain.fields), isTrue);

    final legacyX = SyncRecordCrypto(
      vaultKeyBytes: key,
      random: Random(53),
      cryptoVersion: firebaseSyncCryptoVersionXChaCha20V1,
    );
    final xRecord = await legacyX.encryptRecord(
      vaultId: 'vault-1',
      record: plain,
      revision: 1,
      updatedAt: 1000,
      deviceId: 'device-a',
    );
    expect(xRecord.cryptoVersion, 'xchacha20-poly1305-v1');
    expect(base64.decode(xRecord.nonce).length, 24);
    expect(
      syncFieldsEqual(
        (await current.decryptRecord(vaultId: 'vault-1', record: xRecord))
            .fields,
        plain.fields,
      ),
      isTrue,
    );

    final tombstonePlain = plain.withFields(<String, Object?>{
      ...plain.fields,
      'deleted_at': 777,
    });
    final legacyTombstone = await legacy.encryptRecord(
      vaultId: 'vault-1',
      record: tombstonePlain,
      revision: 2,
      updatedAt: 1000,
      deviceId: 'device-a',
    );
    expect(legacyTombstone.deletedAt, 777);
    expect(
      (await current.decryptRecord(
        vaultId: 'vault-1',
        record: legacyTombstone,
      ))
          .fields['deleted_at'],
      777,
    );
    await expectLater(
      current.decryptRecord(
        vaultId: 'vault-1',
        record: _remoteWith(
          legacyTombstone,
          deletedAt: 778,
          overrideDeletedAt: true,
        ),
      ),
      throwsA(isA<SyncCryptoException>()),
    );
  });

  test('bọc khóa vault bằng X25519 + HKDF + AES-GCM', () async {
    final codec = VaultKeyEnvelopeCodec(random: Random(3));
    final a = await X25519().newKeyPair();
    final b = await X25519().newKeyPair();
    final other = await X25519().newKeyPair();
    final vaultKey = List<int>.generate(32, (index) => 255 - index);

    final envelope = await codec.wrap(
      vaultKeyBytes: vaultKey,
      ownExchangeKeyPair: a,
      otherExchangePublicKey: await b.extractPublicKey(),
      info: 'lichviet-firebase-key-v1|vault-1|device-b',
    );
    expect(envelope['algorithm'], firebaseVaultKeyAlgorithm);
    expect(envelope['ciphertext'], isA<String>());
    expect((envelope['ciphertext']! as String).isNotEmpty, isTrue);
    expect((envelope['nonce']! as String).isNotEmpty, isTrue);

    final unwrapped = await codec.unwrap(
      envelope: envelope,
      ownExchangeKeyPair: b,
      otherExchangePublicKey: await a.extractPublicKey(),
      info: 'lichviet-firebase-key-v1|vault-1|device-b',
    );
    expect(unwrapped, vaultKey);

    await expectLater(
      codec.unwrap(
        envelope: envelope,
        ownExchangeKeyPair: other,
        otherExchangePublicKey: await a.extractPublicKey(),
        info: 'lichviet-firebase-key-v1|vault-1|device-b',
      ),
      throwsA(isA<SyncCryptoException>()),
    );
  });

  test('hợp nhất theo trường và quy tắc cố định khi cùng sửa một trường', () {
    final base = <String, Object?>{
      'title': 'A',
      'time_minutes': 480,
      'description': 'x',
    };
    final disjoint = mergeSyncRecordFields(
      base: base,
      local: <String, Object?>{...base, 'title': 'B'},
      remote: <String, Object?>{...base, 'time_minutes': 600},
      localRevision: 2,
      remoteRevision: 2,
      localDeviceId: 'device-a',
      remoteDeviceId: 'device-b',
    );
    expect(disjoint.conflictingFields, isEmpty);
    expect(disjoint.fields['title'], 'B');
    expect(disjoint.fields['time_minutes'], 600);
    expect(disjoint.fields['description'], 'x');

    final remoteWins = mergeSyncRecordFields(
      base: base,
      local: <String, Object?>{...base, 'title': 'C'},
      remote: <String, Object?>{...base, 'title': 'D'},
      localRevision: 2,
      remoteRevision: 2,
      localDeviceId: 'device-a',
      remoteDeviceId: 'device-b',
    );
    expect(remoteWins.conflictingFields, <String>['title']);
    expect(remoteWins.winner, 'remote');
    expect(remoteWins.fields['title'], 'D');

    final localWins = mergeSyncRecordFields(
      base: base,
      local: <String, Object?>{...base, 'title': 'C'},
      remote: <String, Object?>{...base, 'title': 'D'},
      localRevision: 2,
      remoteRevision: 2,
      localDeviceId: 'device-z',
      remoteDeviceId: 'device-b',
    );
    expect(localWins.winner, 'local');
    expect(localWins.fields['title'], 'C');

    final higherRevision = mergeSyncRecordFields(
      base: base,
      local: <String, Object?>{...base, 'title': 'C'},
      remote: <String, Object?>{...base, 'title': 'D'},
      localRevision: 2,
      remoteRevision: 3,
      localDeviceId: 'device-z',
      remoteDeviceId: 'device-b',
    );
    expect(higherRevision.winner, 'remote');
    expect(higherRevision.fields['title'], 'D');
  });

  test('đồng bộ hai chiều, Firestore chỉ nhận bản mã', () async {
    final remote = _FakeSyncRemote();
    final a = await createDevice(remote, uid: _uid);
    final b = await createDevice(remote);
    b.gateway.account = const FirebaseSyncAccount(
      uid: _uid,
      email: 'nguoi.dung@example.com',
      displayName: 'Người dùng trên iOS',
    );

    await a.events.save(buildEvent());
    await a.notes.save(buildNote());
    a.settings.values['fontScale'] = 1.2;

    final first = await a.engine.sync();
    expect(first.state, FirebaseSyncState.synced);
    expect(first.uid, _uid);
    expect(first.lastSyncAt, isNotNull);

    final vaultId = await a.storage.read(key: 'sync_vault_id');
    expect(vaultId, isNotNull);
    final vaultKey = remote.vaultKey(_uid, vaultId!);
    expect(remote.vaults[vaultKey], isNotNull);
    expect(remote.devices[vaultKey]?.length, 1);
    expect(remote.records[vaultKey]?.length, 3);
    expect(remote.syncMetadata[vaultKey]?.isNotEmpty, isTrue);

    final vaultRaw = jsonEncode(remote.vaults[vaultKey]!.toMap());
    expect(vaultRaw.contains('Giỗ'), isFalse);
    expect(vaultRaw.contains('fontScale'), isFalse);
    final recordsRaw = jsonEncode(
      remote.records[vaultKey]!.values
          .map((record) => record.toMap())
          .toList(growable: false),
    );
    expect(recordsRaw.contains('Giỗ'), isFalse);
    expect(recordsRaw.contains('Chuẩn bị lễ'), isFalse);
    expect(recordsRaw.contains('fontScale'), isFalse);

    await shareVaultIdentity(a, b);
    final second = await b.engine.sync();
    expect(second.state, FirebaseSyncState.synced);
    expect(second.uid, _uid);

    expect((await b.events.getAll()).length, 1);
    expect((await b.events.getAll()).first.title, 'Giỗ bà');
    expect((await b.notes.getAll()).length, 1);
    expect(b.settings.values['fontScale'], 1.2);

    final noteB = (await b.notes.getAll()).first;
    await b.notes.save(
      noteB.copyWith(
        title: 'Đã sửa trên iOS',
        content: 'Nội dung mới trên iOS',
        updatedAt: DateTime(2024, 5, 13),
      ),
    );
    final pushedByB = await b.engine.sync();
    expect(pushedByB.state, FirebaseSyncState.synced);

    final pulledByA = await a.engine.sync();
    expect(pulledByA.state, FirebaseSyncState.synced);
    final noteA = (await a.notes.getAll()).first;
    expect(noteA.title, 'Đã sửa trên iOS');
    expect(noteA.content, 'Nội dung mới trên iOS');

    final dbA = await a.db.database;
    await dbA.insert('prayer_favorites', <String, Object?>{
      'article_id': 'prayer-1',
      'created_at': 1000,
    });
    expect((await a.engine.sync()).state, FirebaseSyncState.synced);
    expect((await b.engine.sync()).state, FirebaseSyncState.synced);
    final dbB = await b.db.database;
    expect((await dbB.query('prayer_favorites')).length, 1);

    await dbA.delete(
      'prayer_favorites',
      where: 'article_id = ?',
      whereArgs: <Object?>['prayer-1'],
    );
    expect((await a.engine.sync()).state, FirebaseSyncState.synced);
    final favoriteRecord =
        remote.records[vaultKey]![SyncRecordTypes.recordIdFor(
      SyncRecordTypes.favorite,
      'prayer-1',
    )];
    expect(favoriteRecord?.deletedAt, isNotNull);

    expect((await b.engine.sync()).state, FirebaseSyncState.synced);
    expect((await dbB.query('prayer_favorites')).isEmpty, isTrue);

    await a.close();
    await b.close();
  });

  test(
    'mất mạng: dữ liệu local vẫn dùng được và tự đồng bộ lại khi có mạng',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent());

      remote.offline = true;
      final offline = await a.engine.sync();
      expect(offline.state, FirebaseSyncState.waitingForNetwork);
      expect(offline.message, isNotNull);
      expect((await a.events.getAll()).length, 1);

      final waiting = await a.engine.status();
      expect(waiting.state, FirebaseSyncState.waitingForNetwork);
      expect(waiting.pendingRecords, greaterThan(0));

      remote.offline = false;
      final online = await a.engine.sync();
      expect(online.state, FirebaseSyncState.synced);
      final vaultId = await a.storage.read(key: 'sync_vault_id');
      expect(
        remote.records[remote.vaultKey(_uid, vaultId!)]?.isNotEmpty,
        isTrue,
      );

      remote.nextError = const SocketException('mất mạng');
      expect(
        (await a.engine.sync()).state,
        FirebaseSyncState.waitingForNetwork,
      );
      await a.close();
    },
  );

  test('chưa đăng nhập, hủy đăng nhập, đăng xuất và chưa cấu hình', () async {
    final remote = _FakeSyncRemote();
    final signedOut = await createDevice(remote);
    final statusSignedOut = await signedOut.engine.status();
    expect(statusSignedOut.state, FirebaseSyncState.notSignedIn);
    expect(statusSignedOut.uid, isNull);

    signedOut.gateway.nextSignInResult = null;
    final cancelled = await signedOut.engine.signInWithGoogle();
    expect(cancelled.state, FirebaseSyncState.notSignedIn);
    expect(remote.vaults, isEmpty);
    expect(remote.putCalls, 0);

    signedOut.gateway.nextSignInResult = const FirebaseSyncAccount(
      uid: _uid,
      email: 'nguoi.dung@example.com',
    );
    await signedOut.events.save(buildEvent());
    final signedIn = await signedOut.engine.signInWithGoogle();
    expect(signedIn.state, FirebaseSyncState.synced);
    expect(signedIn.uid, _uid);
    expect(signedIn.pendingRecords, 0);

    final signedOutAgain = await signedOut.engine.signOut();
    expect(signedOutAgain.state, FirebaseSyncState.notSignedIn);
    expect((await signedOut.events.getAll()).length, 1);

    final notConfigured = await createDevice(
      remote,
      config: const FirebaseClientConfig(
        projectId: '',
        apiKey: '',
        appId: '',
        messagingSenderId: '',
      ),
    );
    final status = await notConfigured.engine.status();
    expect(status.configured, isFalse);
    expect(status.state, FirebaseSyncState.notConfigured);
    expect(
      (await notConfigured.engine.sync()).state,
      FirebaseSyncState.notConfigured,
    );
    expect(
      (await notConfigured.engine.signInWithGoogle()).state,
      FirebaseSyncState.notConfigured,
    );

    await signedOut.close();
    await notConfigured.close();
  });

  test('lỗi xác thực, quyền, hạn mức và mã hóa được phân loại đúng', () async {
    final remote = _FakeSyncRemote();
    final a = await createDevice(remote, uid: _uid);
    await a.events.save(buildEvent());
    expect((await a.engine.sync()).state, FirebaseSyncState.synced);

    a.gateway.nextError = const _FakeFirebaseError('unauthenticated');
    final authError = await a.engine.sync();
    expect(authError.state, FirebaseSyncState.authError);

    remote.nextError = const _FakeFirebaseError('resource-exhausted');
    final quota = await a.engine.sync();
    expect(quota.state, FirebaseSyncState.quotaExceeded);
    expect((await a.events.getAll()).length, 1);

    remote.nextError = const _FakeFirebaseError('permission-denied');
    expect((await a.engine.sync()).state, FirebaseSyncState.permissionError);

    final vaultId = await a.storage.read(key: 'sync_vault_id');
    final deviceId = await a.storage.read(key: 'sync_device_id');
    expect(vaultId, isNotNull);
    expect(deviceId, isNotNull);
    final device = remote.devices[remote.vaultKey(_uid, vaultId!)]![deviceId!]!;
    remote.devices[remote.vaultKey(_uid, vaultId)]![deviceId] = SyncDeviceInfo(
      deviceId: device.deviceId,
      deviceName: device.deviceName,
      identityPublicKey: device.identityPublicKey,
      exchangePublicKey: device.exchangePublicKey,
      createdAt: device.createdAt,
      lastSeenAt: device.lastSeenAt,
      revokedAt: 12345,
      keyEnvelope: device.keyEnvelope,
      keyEnvelopeWrappedBy: device.keyEnvelopeWrappedBy,
    );
    final revoked = await a.engine.sync();
    expect(revoked.state, FirebaseSyncState.permissionError);
    expect((await a.events.getAll()).length, 1);

    remote.devices[remote.vaultKey(_uid, vaultId)]![deviceId] = device;
    final fresh = await createDevice(remote);
    fresh.gateway.account = const FirebaseSyncAccount(
      uid: _uid,
      email: 'nguoi.dung@example.com',
    );
    await fresh.storage.write(key: 'sync_vault_id', value: vaultId);
    final noKey = await fresh.engine.sync();
    expect(noKey.state, FirebaseSyncState.cryptoError);
    expect(noKey.message, isNotNull);

    final bucket = remote.records[remote.vaultKey(_uid, vaultId)]!;
    final recordId = SyncRecordTypes.recordIdFor(
      SyncRecordTypes.event,
      _eventId,
    );
    final original = bucket[recordId]!;
    final tamperedBytes = base64.decode(original.ciphertext);
    tamperedBytes[0] = tamperedBytes[0] ^ 0x01;
    bucket[recordId] = SyncRemoteRecord(
      recordId: original.recordId,
      recordType: original.recordType,
      revision: original.revision,
      updatedAt: original.updatedAt,
      deviceId: original.deviceId,
      deletedAt: original.deletedAt,
      schemaVersion: original.schemaVersion,
      cryptoVersion: original.cryptoVersion,
      ciphertext: base64.encode(tamperedBytes),
      nonce: original.nonce,
    );
    final tampered = await a.engine.sync();
    expect(tampered.state, FirebaseSyncState.cryptoError);
    bucket[recordId] = original;

    await a.close();
    await fresh.close();
  });

  test(
    'xung đột cùng trường: lưu lịch sử, chọn theo (revision, deviceId), khôi phục',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );
      await a.events.save(buildEvent(title: 'Ban đầu'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);

      final deviceA = (await a.storage.read(key: 'sync_device_id'))!;
      final deviceB = (await b.storage.read(key: 'sync_device_id'))!;
      expect(deviceA, isNot(deviceB));

      await a.events.save(
        buildEvent(
          title: 'Sửa trên A',
        ).copyWith(updatedAt: DateTime(2024, 5, 14)),
      );
      await b.events.save(
        buildEvent(
          title: 'Sửa trên B',
        ).copyWith(updatedAt: DateTime(2024, 5, 14)),
      );
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final mergedByB = await b.engine.sync();
      expect(mergedByB.state, FirebaseSyncState.synced);

      final winnerTitle =
          deviceA.compareTo(deviceB) > 0 ? 'Sửa trên A' : 'Sửa trên B';
      expect((await b.events.getAll()).first.title, winnerTitle);
      expect(mergedByB.conflictCount, greaterThan(0));

      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.event,
        _eventId,
      );
      final vaultId = (await b.storage.read(key: 'sync_vault_id'))!;
      final mergedBucket = remote.records[remote.vaultKey(_uid, vaultId)]!;
      final mergedCrypto = SyncRecordCrypto(
        vaultKeyBytes: base64.decode(
          (await b.storage.read(key: 'sync_vault_key'))!,
        ),
      );
      expect(mergedBucket[recordId]!.cryptoVersion, firebaseSyncCryptoVersion);
      expect(
        (await mergedCrypto.decryptRecord(
          vaultId: vaultId,
          record: mergedBucket[recordId]!,
        ))
            .fields['title'],
        winnerTitle,
      );
      final conflicts = await b.engine.conflicts();
      expect(conflicts, isNotEmpty);
      expect(conflicts.first.recordId, recordId);
      expect(conflicts.first.conflictingFields, contains('title'));
      expect(conflicts.first.resolution, contains('merged_'));

      final history = await b.engine.historyFor(recordId);
      expect(history.length, greaterThanOrEqualTo(2));
      final recent = await b.engine.recentHistory(limit: 10);
      expect(recent.any((entry) => entry.recordId == recordId), isTrue);
      final activity = await b.engine.recentActivity(limit: 10);
      expect(activity, isNotEmpty);
      expect(activity.first.state, FirebaseSyncState.synced);
      final localVersion = history.firstWhere(
        (entry) => entry.source == 'local',
      );
      await b.engine.restoreHistory(localVersion.id);
      expect((await b.events.getAll()).first.title, 'Sửa trên B');
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect(mergedBucket[recordId]!.cryptoVersion, firebaseSyncCryptoVersion);
      expect(
        (await mergedCrypto.decryptRecord(
          vaultId: vaultId,
          record: mergedBucket[recordId]!,
        ))
            .fields['title'],
        'Sửa trên B',
      );

      await a.close();
      await b.close();
    },
  );

  test('gửi lại không lặp dữ liệu và tombstone được giữ lại', () async {
    final remote = _FakeSyncRemote();
    final a = await createDevice(remote, uid: _uid);
    await a.events.save(buildEvent());
    expect((await a.engine.sync()).state, FirebaseSyncState.synced);

    final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
    final bucket = remote.records[remote.vaultKey(_uid, vaultId)]!;
    final recordId = SyncRecordTypes.recordIdFor(
      SyncRecordTypes.event,
      _eventId,
    );
    final revisionBefore = bucket[recordId]!.revision;
    final putCallsBefore = remote.putCalls;

    final db = await a.db.database;
    await db.delete('firebase_sync_records');
    expect((await a.engine.sync()).state, FirebaseSyncState.synced);
    expect(remote.putCalls, putCallsBefore);
    expect(bucket[recordId]!.revision, revisionBefore);
    expect((await a.events.getAll()).length, 1);

    final syncRows = await db.query('firebase_sync_records');
    expect(syncRows.length, 2);

    await a.events.save(
      buildEvent().copyWith(
        deletedAt: DateTime(2024, 5, 15),
        updatedAt: DateTime(2024, 5, 15),
      ),
    );
    expect((await a.engine.sync()).state, FirebaseSyncState.synced);
    expect(bucket[recordId]!.deletedAt, isNotNull);
    final row = await db.query(
      'firebase_sync_records',
      where: 'record_id = ?',
      whereArgs: <Object?>[recordId],
    );
    expect(row.single['deleted_at'], isNotNull);

    await a.close();
  });

  test(
    'nhắc việc được mã hóa và đồng bộ hai chiều, xóa lan tombstone',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );
      final dbA = await a.db.database;
      await dbA.insert('reminders', <String, Object?>{
        'id': 'reminder_$_eventId',
        'event_id': _eventId,
        'event_source': 'personal',
        'minutes_before': 1440,
        'scheduled_at': 1715472000000,
        'notification_id': 12345,
        'is_enabled': 1,
        'created_at': 1715460000000,
      });
      final first = await a.engine.sync();
      expect(first.state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final bucket = remote.records[remote.vaultKey(_uid, vaultId)]!;
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.reminder,
        _eventId,
      );
      final remoteRecord = bucket[recordId];
      expect(remoteRecord, isNotNull);
      expect(remoteRecord!.recordType, SyncRecordTypes.reminder);
      final remoteMap = remoteRecord.toMap();
      expect(jsonEncode(remoteMap).contains('minutes_before'), isFalse);
      expect(jsonEncode(remoteMap).contains('1440'), isFalse);
      expect(remoteRecord.uuid, syncRecordUuid(recordId));

      await shareVaultIdentity(a, b);
      final second = await b.engine.sync();
      expect(second.state, FirebaseSyncState.synced);
      final dbB = await b.db.database;
      final rowsB = await dbB.query('reminders');
      expect(rowsB.length, 1);
      expect(rowsB.first['event_id'], _eventId);
      expect(rowsB.first['minutes_before'], 1440);
      expect(rowsB.first['scheduled_at'], 1715472000000);
      expect(rowsB.first['event_source'], 'personal');
      expect(rowsB.first['is_enabled'], 1);

      await dbB.delete(
        'reminders',
        where: 'event_id = ?',
        whereArgs: <Object?>[_eventId],
      );
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect(bucket[recordId]!.deletedAt, isNotNull);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect((await dbA.query('reminders')).isEmpty, isTrue);

      await a.close();
      await b.close();
    },
  );

  test('nhập vault Cloudflare cũ rồi mã hóa lại lên Firestore', () async {
    final remote = _FakeSyncRemote();
    final a = await createDevice(remote, uid: _uid);
    final source = _FakeLegacySource()
      ..payload = <String, Object?>{
        'events': <Object?>[
          <String, Object?>{...buildEvent().toMap(), 'source': 'personal'},
        ],
        'notes': <Object?>[buildNote().toMap()],
        'prayerFavorites': <Object?>[
          <String, Object?>{'article_id': 'prayer-1', 'created_at': 1000},
        ],
        'prayerHistory': <Object?>[
          <String, Object?>{
            'article_id': 'prayer-1',
            'last_read_at': 2000,
            'read_count': 2,
          },
        ],
        'settings': <String, Object?>{
          ..._FakeSettingsStore._defaultSettings(),
          'fontScale': 1.15,
        },
      };
    final importer = LegacyCloudflareVaultImporter(
      source: source,
      backup: a.backup,
      engine: a.engine,
    );

    final result = await importer.importVault();
    expect(result.events, 1);
    expect(result.notes, 1);
    expect(result.favorites, 1);
    expect(result.history, 1);
    expect(result.settings, isTrue);
    expect((await a.events.getAll()).length, 1);
    expect((await a.notes.getAll()).length, 1);
    final db = await a.db.database;
    expect((await db.query('prayer_favorites')).length, 1);
    expect((await db.query('firebase_sync_records')).length, 0);
    final importedAt = await a.engine.lastLegacyImportAt();
    expect(importedAt, isNotNull);

    expect((await a.engine.sync()).state, FirebaseSyncState.synced);
    final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
    final bucket = remote.records[remote.vaultKey(_uid, vaultId)]!;
    expect(bucket.length, 5);
    expect(bucket.values.every((record) => record.deletedAt == null), isTrue);
    // Bản sao lưu/khôi phục rồi đồng bộ lại đều mã hóa bằng AAD v2.
    expect(
      bucket.values.every(
        (record) => record.cryptoVersion == firebaseSyncCryptoVersion,
      ),
      isTrue,
    );
    final importedCrypto = SyncRecordCrypto(
      vaultKeyBytes: base64.decode(
        (await a.storage.read(key: 'sync_vault_key'))!,
      ),
    );
    for (final record in bucket.values) {
      final plain = await importedCrypto.decryptRecord(
        vaultId: vaultId,
        record: record,
      );
      expect(plain.recordId, record.recordId);
    }

    final emptySource = _FakeLegacySource();
    final emptyImporter = LegacyCloudflareVaultImporter(
      source: emptySource,
      backup: a.backup,
      engine: a.engine,
    );
    await expectLater(
      emptyImporter.importVault(),
      throwsA(isA<LegacyVaultImportException>()),
    );
    expect(emptySource.calls, 1);
    await a.close();
  });

  test(
    'khóa khôi phục: hiển thị một lần, không lưu plaintext, khôi phục thiết bị mới',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Dữ liệu khôi phục'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);

      final devicesBefore = await a.engine.devices();
      expect(devicesBefore.length, 1);
      final deviceA = devicesBefore.first;
      expect(deviceA.deviceId, isNotEmpty);
      expect(deviceA.deviceName, isNotEmpty);
      expect(deviceA.identityPublicKey, isNotEmpty);
      expect(deviceA.exchangePublicKey, isNotEmpty);
      expect(deviceA.createdAt, greaterThan(0));
      expect(deviceA.lastSeenAt, greaterThan(0));
      expect(deviceA.revokedAt, isNull);

      final vaultBefore = await a.engine.vaultInfo();
      expect(vaultBefore, isNotNull);
      expect(vaultBefore!.hasRecoveryKey, isFalse);

      final recoveryKey = await a.engine.rotateRecoveryKey();
      final normalized = normalizeFirebaseRecoveryKey(recoveryKey);
      expect(normalized.length, firebaseRecoveryKeyLength);
      final vaultAfter = await a.engine.vaultInfo();
      expect(vaultAfter!.hasRecoveryKey, isTrue);
      expect(vaultAfter.recoveryKeyVersion, 1);
      expect(vaultAfter.recoveryKeyUpdatedAt, isNotNull);
      expect(
        jsonEncode(vaultAfter.recoveryKeyEnvelope).contains(normalized),
        isFalse,
      );

      final wrongKey = formatFirebaseRecoveryKey(
        List<String>.filled(firebaseRecoveryKeyLength, '0').join(),
      );
      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Máy mới',
      );
      await expectLater(
        b.engine.recoverWithRecoveryKey(wrongKey),
        throwsA(isA<FirebaseSyncException>()),
      );
      await b.engine.recoverWithRecoveryKey(recoveryKey, deviceName: 'Máy mới');
      final syncedB = await b.engine.sync();
      expect(syncedB.state, FirebaseSyncState.synced);
      expect((await b.events.getAll()).first.title, 'Dữ liệu khôi phục');

      final devicesAfter = await a.engine.devices();
      expect(devicesAfter.length, 2);
      final newDevice = devicesAfter.firstWhere(
        (device) => device.deviceId != deviceA.deviceId,
      );
      expect(newDevice.deviceName, 'Máy mới');
      expect(newDevice.revokedAt, isNull);

      await a.close();
      await b.close();
    },
  );

  test(
    'mã liên kết một lần: giới hạn thử, thiết bị cũ ký challenge, deviceId không đủ',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Liên kết thiết bị'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final key = remote.vaultKey(_uid, vaultId);
      final deviceA = (await a.storage.read(key: 'sync_device_id'))!;

      final firstCode = await a.engine.createLinkCode();
      final normalizedFirst = normalizeFirebaseLinkCode(firstCode.code);
      expect(normalizedFirst.length, firebaseLinkCodeLength);
      expect(firstCode.attemptsLeft, 5);
      final storedLink = remote.links[key]![firstCode.linkId]!;
      expect(storedLink.codeHash, isNotEmpty);
      expect(jsonEncode(storedLink.toMap()).contains(normalizedFirst), isFalse);
      final ttl = storedLink.expiresAt - storedLink.createdAt;
      expect(ttl, greaterThan(0));
      expect(ttl, lessThanOrEqualTo(10 * 60 * 1000));

      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Máy B',
      );
      for (var attempt = 0; attempt < 5; attempt++) {
        await expectLater(
          b.engine.requestLinkJoin(formatFirebaseLinkCode('00000000')),
          throwsA(isA<FirebaseSyncException>()),
        );
      }
      expect(remote.links[key]![firstCode.linkId]!.attemptsLeft, 0);
      await expectLater(
        b.engine.requestLinkJoin(firstCode.code),
        throwsA(isA<FirebaseSyncException>()),
      );

      final secondCode = await a.engine.createLinkCode();
      final request = await b.engine.requestLinkJoin(
        secondCode.code,
        deviceName: 'Máy B',
      );
      expect(await b.engine.completeLinkJoin(request), isFalse);
      expect(await a.engine.approvePendingLinkJoins(), 1);
      final approved = remote.links[key]![secondCode.linkId]!;
      expect(approved.approverDeviceId, deviceA);
      expect(approved.signature, isNotEmpty);
      expect(approved.encryptedKeyEnvelope, isNotNull);
      expect(approved.challenge, isNotNull);
      expect(await b.engine.completeLinkJoin(request), isTrue);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect((await b.events.getAll()).first.title, 'Liên kết thiết bị');
      final deviceB = await b.storage.read(key: 'sync_device_id');
      expect(
        (await a.engine.devices()).any((device) => device.deviceId == deviceB),
        isTrue,
      );

      // deviceId không phải bằng chứng: sửa challenge sau khi thiết bị cũ ký.
      final thirdCode = await a.engine.createLinkCode();
      final c = await createDevice(remote);
      c.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Máy C',
      );
      final requestC = await c.engine.requestLinkJoin(thirdCode.code);
      expect(await c.engine.completeLinkJoin(requestC), isFalse);
      expect(await a.engine.approvePendingLinkJoins(), 1);
      final fullLink = remote.links[key]![thirdCode.linkId]!;
      remote.links[key]![thirdCode.linkId] = fullLink.copyWith(
        challenge: 'challenge-da-bi-sua',
      );
      await expectLater(
        c.engine.completeLinkJoin(requestC),
        throwsA(
          isA<FirebaseSyncException>().having(
            (error) => error.message,
            'message',
            contains('Chữ ký'),
          ),
        ),
      );
      remote.links[key]![thirdCode.linkId] = fullLink;
      expect(await c.engine.completeLinkJoin(requestC), isTrue);

      await a.close();
      await b.close();
      await c.close();
    },
  );

  test(
    'mã liên kết mới 12 ký tự, rõ thời hạn và vẫn nhận mã cũ 8 ký tự còn hạn',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Liên kết mã dài'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final key = remote.vaultKey(_uid, vaultId);
      final deviceA = (await a.storage.read(key: 'sync_device_id'))!;

      final code = await a.engine.createLinkCode();
      expect(firebaseLinkCodeRandomBytes * 8, greaterThanOrEqualTo(56));
      final normalized = normalizeFirebaseLinkCode(code.code);
      expect(normalized.length, firebaseLinkCodeLength);
      expect(firebaseLinkCodeLength, 12);
      expect(code.code, formatFirebaseLinkCode(normalized));
      expect(code.code.split('-').length, 3);
      final stored = remote.links[key]![code.linkId]!;
      expect(stored.revision, 1);
      expect(stored.approvalNonce, isNull);
      expect(jsonEncode(stored.toMap()).contains(normalized), isFalse);
      final ttl = stored.expiresAt - stored.createdAt;
      expect(ttl, greaterThan(0));
      expect(ttl, lessThanOrEqualTo(10 * 60 * 1000));
      expect(code.expiresAt, stored.expiresAt);

      // Mã cũ 8 ký tự còn hạn vẫn dùng được và được nâng lên chữ ký v2.
      const legacyCode = 'ABCD2345';
      const legacyLinkId = 'abcdef0123456789abcdef0123456789';
      final now = DateTime.now().millisecondsSinceEpoch;
      remote.links[key]![legacyLinkId] = SyncLinkInfo(
        linkId: legacyLinkId,
        codeHash: hashFirebaseLinkCode(legacyLinkId, legacyCode),
        createdByDeviceId: deviceA,
        createdAt: now,
        expiresAt: now + 10 * 60 * 1000,
        attemptsLeft: 5,
      );
      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Máy B',
      );
      final request = await b.engine.requestLinkJoin(
        formatFirebaseLinkCode(legacyCode),
        deviceName: 'Máy B',
      );
      expect(request.linkId, legacyLinkId);
      expect(request.challenge, isNotEmpty);
      expect(request.revision, 1);
      expect(await b.engine.completeLinkJoin(request), isFalse);
      expect(await a.engine.approvePendingLinkJoins(), 1);
      final approved = remote.links[key]![legacyLinkId]!;
      expect(approved.approvalNonce, isNotNull);
      expect(approved.revision, 2);
      expect(approved.approverDeviceId, deviceA);
      expect(await b.engine.completeLinkJoin(request), isTrue);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect((await b.events.getAll()).first.title, 'Liên kết mã dài');

      await a.close();
      await b.close();
    },
  );

  test(
    'mã liên kết hết hạn không dùng lại được',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Hết hạn'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final key = remote.vaultKey(_uid, vaultId);
      final code = await a.engine.createLinkCode();
      final stored = remote.links[key]![code.linkId]!;
      final now = DateTime.now().millisecondsSinceEpoch;
      remote.links[key]![code.linkId] = SyncLinkInfo(
        linkId: stored.linkId,
        codeHash: stored.codeHash,
        createdByDeviceId: stored.createdByDeviceId,
        createdAt: now - 20 * 60 * 1000,
        expiresAt: now - 1000,
        attemptsLeft: stored.attemptsLeft,
        revision: stored.revision,
      );
      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Máy B',
      );
      await expectLater(
        b.engine.requestLinkJoin(code.code),
        throwsA(
          isA<FirebaseSyncException>().having(
            (error) => error.message,
            'message',
            contains('hết hạn'),
          ),
        ),
      );
      expect(remote.links[key]![code.linkId]!.attemptsLeft, 5);

      await a.close();
      await b.close();
    },
  );

  test(
    'hai yêu cầu đồng thời: chỉ một thiết bị nhận mã, không vượt số lượt thử',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Đồng thời'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final key = remote.vaultKey(_uid, vaultId);
      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
      );
      final c = await createDevice(remote);
      c.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
      );
      Future<Object?> tryJoin(FirebaseSyncEngine engine, String code) async {
        try {
          return await engine.requestLinkJoin(code);
        } on FirebaseSyncException catch (error) {
          return error;
        }
      }

      final code = await a.engine.createLinkCode();
      final results = await Future.wait<Object?>([
        tryJoin(b.engine, code.code),
        tryJoin(c.engine, code.code),
      ]);
      final deviceB = (await b.storage.read(key: 'sync_device_id'))!;
      final deviceC = (await c.storage.read(key: 'sync_device_id'))!;
      final requests = results.whereType<FirebaseLinkJoinRequest>().toList();
      expect(requests.length, 1);
      expect(results.whereType<FirebaseSyncException>().length, 1);
      final stored = remote.links[key]![code.linkId]!;
      expect(stored.attemptsLeft, 4);
      expect(stored.revision, 2);
      expect([deviceB, deviceC], contains(stored.joinerDeviceId));
      final winnerDevice = stored.joinerDeviceId == deviceB ? b : c;
      final loser = stored.joinerDeviceId == deviceB ? c : b;
      // Mã đã có thiết bị mới thì thiết bị khác không nhận tiếp.
      await expectLater(
        loser.engine.requestLinkJoin(code.code),
        throwsA(isA<FirebaseSyncException>()),
      );
      final request = requests.single;
      expect(await winnerDevice.engine.completeLinkJoin(request), isFalse);
      expect(await a.engine.approvePendingLinkJoins(), 1);
      expect(await winnerDevice.engine.completeLinkJoin(request), isTrue);
      // Mã đã dùng không thể dùng lại cho thiết bị khác.
      await expectLater(
        loser.engine.requestLinkJoin(code.code),
        throwsA(isA<FirebaseSyncException>()),
      );
      expect(
          (await winnerDevice.engine.sync()).state, FirebaseSyncState.synced);
      expect((await winnerDevice.events.getAll()).first.title, 'Đồng thời');

      // Hai lần nhập sai đồng thời không làm số lượt thử âm.
      final wrongCode = await a.engine.createLinkCode();
      final wrongStored = remote.links[key]![wrongCode.linkId]!;
      remote.links[key]![wrongCode.linkId] = wrongStored.copyWith(
        attemptsLeft: 1,
      );
      final wrongResults = await Future.wait<Object?>([
        tryJoin(b.engine, formatFirebaseLinkCode('00000000')),
        tryJoin(c.engine, formatFirebaseLinkCode('00000000')),
      ]);
      expect(wrongResults.whereType<FirebaseSyncException>().length, 2);
      final afterWrong = remote.links[key]![wrongCode.linkId]!;
      expect(afterWrong.attemptsLeft, 0);
      expect(afterWrong.revision, 2);

      await a.close();
      await b.close();
      await c.close();
    },
  );

  test(
    'chống phát lại: nonce một lần, chữ ký và revision của xác nhận cũ',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Chống phát lại'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final key = remote.vaultKey(_uid, vaultId);
      final code = await a.engine.createLinkCode();
      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Máy B',
      );
      final request = await b.engine.requestLinkJoin(code.code);
      expect(await b.engine.completeLinkJoin(request), isFalse);
      expect(await a.engine.approvePendingLinkJoins(), 1);
      final approved = remote.links[key]![code.linkId]!;
      expect(approved.approvalNonce, isNotNull);
      expect(approved.revision, 3);

      // Sửa nonce sau khi thiết bị cũ ký làm chữ ký sai.
      remote.links[key]![code.linkId] = approved.copyWith(
        approvalNonce: List<String>.filled(32, 'f').join(),
      );
      await expectLater(
        b.engine.completeLinkJoin(request),
        throwsA(
          isA<FirebaseSyncException>().having(
            (error) => error.message,
            'message',
            contains('Chữ ký'),
          ),
        ),
      );
      // Yêu cầu có revision mới hơn link (link bị đưa về bản cũ) bị coi là
      // phát lại dù chữ ký vẫn đúng.
      remote.links[key]![code.linkId] = approved;
      final staleRequest = FirebaseLinkJoinRequest(
        linkId: request.linkId,
        vaultId: request.vaultId,
        expiresAt: request.expiresAt,
        attemptsLeft: request.attemptsLeft,
        challenge: request.challenge,
        revision: request.revision + 5,
      );
      await expectLater(
        b.engine.completeLinkJoin(staleRequest),
        throwsA(
          isA<FirebaseSyncException>().having(
            (error) => error.message,
            'message',
            contains('phát lại'),
          ),
        ),
      );
      // Hoàn tất bình thường rồi phát lại đúng xác nhận cũ (usedAt = null).
      expect(await b.engine.completeLinkJoin(request), isTrue);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      remote.links[key]![code.linkId] = approved;
      await expectLater(
        b.engine.completeLinkJoin(request),
        throwsA(
          isA<FirebaseSyncException>().having(
            (error) => error.message,
            'message',
            contains('phát lại'),
          ),
        ),
      );

      await a.close();
      await b.close();
    },
  );

  test(
    'thu hồi thiết bị: chặn đồng bộ cả khi offline, bọc lại envelope, không tự đăng ký lại',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Ban đầu'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final key = remote.vaultKey(_uid, vaultId);
      final deviceA = (await a.storage.read(key: 'sync_device_id'))!;

      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
      );
      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      final deviceB = (await b.storage.read(key: 'sync_device_id'))!;

      final c = await createDevice(remote);
      c.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
      );
      await shareVaultIdentity(a, c);
      expect((await c.engine.sync()).state, FirebaseSyncState.synced);
      final deviceC = (await c.storage.read(key: 'sync_device_id'))!;

      await a.engine.revokeDevice(deviceB);
      expect(remote.devices[key]![deviceB]!.revokedAt, isNotNull);
      expect(remote.devices[key]![deviceA]!.keyEnvelopeWrappedBy, deviceA);
      expect(remote.devices[key]![deviceC]!.keyEnvelope, isNotNull);
      expect(remote.devices[key]![deviceC]!.keyEnvelopeWrappedBy, deviceA);
      expect((await c.engine.sync()).state, FirebaseSyncState.synced);

      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.event,
        _eventId,
      );
      final revisionBefore = remote.records[key]![recordId]!.revision;

      remote.offline = true;
      await b.events.save(buildEvent(title: 'Sửa khi offline'));
      final offline = await b.engine.sync();
      expect(offline.state, FirebaseSyncState.waitingForNetwork);
      expect((await b.events.getAll()).first.title, 'Sửa khi offline');

      remote.offline = false;
      final revoked = await b.engine.sync();
      expect(revoked.state, FirebaseSyncState.permissionError);
      expect((await b.events.getAll()).first.title, 'Sửa khi offline');
      expect(remote.records[key]![recordId]!.revision, revisionBefore);

      remote.devices[key]!.remove(deviceB);
      final missing = await b.engine.sync();
      expect(missing.state, FirebaseSyncState.permissionError);
      expect(remote.devices[key]!.containsKey(deviceB), isFalse);

      await a.close();
      await b.close();
      await c.close();
    },
  );

  test(
    'xóa tài khoản xóa dữ liệu Firestore theo UID và dữ liệu đồng bộ local',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent());
      await a.notes.save(buildNote());
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      expect(remote.vaults[remote.vaultKey(_uid, vaultId)], isNotNull);
      final db = await a.db.database;
      expect((await db.query('firebase_sync_records')).isNotEmpty, isTrue);

      await a.engine.deleteAccountAndCloudData();
      expect(a.gateway.reauthenticateCalls, 1);
      expect(remote.deleteUserDataCalls, 1);
      expect(remote.vaults, isEmpty);
      expect(remote.devices, isEmpty);
      expect(remote.records, isEmpty);
      expect(remote.links, isEmpty);
      expect(a.gateway.deleteAccountCalls, 1);
      expect(await a.storage.read(key: 'sync_vault_id'), isNull);
      expect(await a.storage.read(key: 'sync_vault_key'), isNull);
      expect(await a.storage.read(key: 'sync_identity_seed'), isNull);
      expect(await a.storage.read(key: 'sync_exchange_seed'), isNull);
      expect(await db.query('firebase_sync_records'), isEmpty);
      expect(await db.query('firebase_sync_history'), isEmpty);
      expect((await a.events.getAll()).length, 1);
      expect((await a.engine.status()).state, FirebaseSyncState.notSignedIn);

      await a.close();
    },
  );

  test(
    'xóa tài khoản: chưa xác thực lại thì giữ nguyên dữ liệu và cho thử lại',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Giữ khi chưa xác thực lại'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final key = remote.vaultKey(_uid, vaultId);
      final db = await a.db.database;
      final recordsBefore = (await db.query('firebase_sync_records')).length;

      a.gateway.reauthenticateResult = false;
      await expectLater(
        a.engine.deleteAccountAndCloudData(),
        throwsA(
          isA<FirebaseSyncException>().having(
            (error) => error.message,
            'message',
            contains('xác thực lại'),
          ),
        ),
      );
      expect(a.gateway.reauthenticateCalls, 1);
      expect(a.gateway.deleteAccountCalls, 0);
      expect(remote.deleteUserDataCalls, 0);
      expect(remote.vaults[key], isNotNull);
      expect(remote.records[key], isNotEmpty);
      expect(await db.query('firebase_sync_records'), hasLength(recordsBefore));
      expect(await a.storage.read(key: 'sync_vault_id'), vaultId);
      expect(await a.storage.read(key: 'sync_vault_key'), isNotNull);
      final status = await a.engine.status();
      expect(status.state, FirebaseSyncState.reauthRequired);
      expect(status.label, 'Cần xác thực lại để xóa tài khoản');
      expect(status.message, contains('xác thực lại'));
      expect(
          (await a.events.getAll()).first.title, 'Giữ khi chưa xác thực lại');

      a.gateway.reauthenticateResult = true;
      await a.engine.deleteAccountAndCloudData();
      expect(a.gateway.reauthenticateCalls, 2);
      expect(remote.deleteUserDataCalls, 1);
      expect(remote.vaults, isEmpty);
      expect(a.gateway.deleteAccountCalls, 1);
      expect(await a.storage.read(key: 'sync_vault_id'), isNull);
      expect(await db.query('firebase_sync_records'), isEmpty);
      expect((await a.events.getAll()).length, 1);
      expect((await a.engine.status()).state, FirebaseSyncState.notSignedIn);

      await a.close();
    },
  );

  test(
    'xóa tài khoản: xác thực lại thất bại/cần đăng nhập gần đây giữ nguyên dữ liệu',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Giữ khi xác thực lại lỗi'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final key = remote.vaultKey(_uid, vaultId);
      final db = await a.db.database;
      final recordsBefore = (await db.query('firebase_sync_records')).length;

      a.gateway.nextReauthenticateError = const _FakeFirebaseError(
        'requires-recent-login',
      );
      await expectLater(
        a.engine.deleteAccountAndCloudData(),
        throwsA(
          isA<FirebaseSyncException>().having(
            (error) => error.message,
            'message',
            allOf(contains('xác thực lại'), contains('gần đây')),
          ),
        ),
      );
      expect(a.gateway.reauthenticateCalls, 1);
      expect(a.gateway.deleteAccountCalls, 0);
      expect(remote.deleteUserDataCalls, 0);
      expect(remote.vaults[key], isNotNull);
      expect(remote.records[key], isNotEmpty);
      expect(await db.query('firebase_sync_records'), hasLength(recordsBefore));
      expect(await a.storage.read(key: 'sync_vault_id'), vaultId);
      expect((await a.engine.status()).state, FirebaseSyncState.reauthRequired);
      expect((await a.events.getAll()).first.title, 'Giữ khi xác thực lại lỗi');

      // Thử lại sau khi có thể xác thực lại gần đây.
      await a.engine.deleteAccountAndCloudData();
      expect(a.gateway.reauthenticateCalls, 2);
      expect(remote.deleteUserDataCalls, 1);
      expect(remote.vaults, isEmpty);
      expect(await db.query('firebase_sync_records'), isEmpty);
      expect((await a.engine.status()).state, FirebaseSyncState.notSignedIn);

      await a.close();
    },
  );

  test(
    'xóa tài khoản: đăng xuất giữa chừng giữ nguyên dữ liệu Firestore và local',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Giữ khi đăng xuất giữa chừng'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final key = remote.vaultKey(_uid, vaultId);
      final db = await a.db.database;
      final recordsBefore = (await db.query('firebase_sync_records')).length;

      a.gateway.signOutDuringReauthenticate = true;
      await expectLater(
        a.engine.deleteAccountAndCloudData(),
        throwsA(
          isA<FirebaseSyncException>().having(
            (error) => error.message,
            'message',
            contains('Phiên đăng nhập đã kết thúc'),
          ),
        ),
      );
      expect(a.gateway.reauthenticateCalls, 1);
      expect(a.gateway.deleteAccountCalls, 0);
      expect(remote.deleteUserDataCalls, 0);
      expect(remote.vaults[key], isNotNull);
      expect(remote.records[key], isNotEmpty);
      expect(await db.query('firebase_sync_records'), hasLength(recordsBefore));
      expect(await a.storage.read(key: 'sync_vault_id'), vaultId);
      expect((await a.engine.status()).state, FirebaseSyncState.notSignedIn);
      expect(
        (await a.events.getAll()).first.title,
        'Giữ khi đăng xuất giữa chừng',
      );

      a.gateway.signOutDuringReauthenticate = false;
      a.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Người dùng',
      );
      await a.engine.deleteAccountAndCloudData();
      expect(a.gateway.reauthenticateCalls, 2);
      expect(remote.deleteUserDataCalls, 1);
      expect(remote.vaults, isEmpty);
      expect(await db.query('firebase_sync_records'), isEmpty);
      expect((await a.events.getAll()).length, 1);

      await a.close();
    },
  );

  test(
    'xóa tài khoản: mất mạng khi xóa dữ liệu Firestore giữ nguyên và báo rõ',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Giữ khi mất mạng'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final key = remote.vaultKey(_uid, vaultId);
      final db = await a.db.database;

      remote.offline = true;
      await expectLater(
        a.engine.deleteAccountAndCloudData(),
        throwsA(
          isA<FirebaseSyncException>().having(
            (error) => error.message,
            'message',
            contains('Không kết nối được Firebase'),
          ),
        ),
      );
      expect(a.gateway.reauthenticateCalls, 1);
      expect(a.gateway.deleteAccountCalls, 0);
      expect(remote.deleteUserDataCalls, 0);
      expect(remote.vaults[key], isNotNull);
      expect(remote.records[key], isNotEmpty);
      expect(await db.query('firebase_sync_records'), isNotEmpty);
      expect(await a.storage.read(key: 'sync_vault_id'), vaultId);
      expect(
          (await a.engine.status()).state, FirebaseSyncState.waitingForNetwork);

      remote.offline = false;
      await a.engine.deleteAccountAndCloudData();
      expect(remote.deleteUserDataCalls, 1);
      expect(remote.vaults, isEmpty);
      expect(await db.query('firebase_sync_records'), isEmpty);
      expect((await a.events.getAll()).length, 1);
      expect((await a.engine.status()).state, FirebaseSyncState.notSignedIn);

      await a.close();
    },
  );

  test(
    'xóa tài khoản: chưa cấu hình Firebase báo lỗi rõ, không xóa dữ liệu',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(
        remote,
        uid: _uid,
        config: const FirebaseClientConfig(
          projectId: '',
          apiKey: '',
          appId: '',
          messagingSenderId: '',
        ),
      );
      await a.events.save(buildEvent(title: 'Giữ khi chưa cấu hình'));
      await expectLater(
        a.engine.deleteAccountAndCloudData(),
        throwsA(
          isA<FirebaseSyncException>().having(
            (error) => error.message,
            'message',
            contains('chưa cấu hình Firebase'),
          ),
        ),
      );
      expect(a.gateway.reauthenticateCalls, 0);
      expect(a.gateway.deleteAccountCalls, 0);
      expect(remote.deleteUserDataCalls, 0);
      expect((await a.engine.status()).state, FirebaseSyncState.notConfigured);
      expect((await a.events.getAll()).length, 1);

      await a.close();
    },
  );

  test(
    'bài văn khấn riêng được mã hóa và đồng bộ hai chiều giữa hai thiết bị',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );

      final initial = buildPersonalPrayer();
      await a.prayers.savePersonalArticle(initial);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final vaultKey = remote.vaultKey(_uid, vaultId);
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.prayer,
        _prayerId,
      );
      final remoteRecord = remote.records[vaultKey]![recordId];
      expect(remoteRecord, isNotNull);
      expect(remoteRecord!.recordType, SyncRecordTypes.prayer);
      expect(remoteRecord.uuid, syncRecordUuid(recordId));
      expect(remoteRecord.revision, 1);
      expect(remoteRecord.deletedAt, isNull);

      final rawRecords = jsonEncode(
        remote.records[vaultKey]!.values
            .map((record) => record.toMap())
            .toList(growable: false),
      );
      expect(rawRecords.contains(initial.title), isFalse);
      expect(rawRecords.contains('A Di Đà'), isFalse);
      expect(rawRecords.contains('Hương, hoa'), isFalse);

      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      final onB = await b.prayers.personalArticles();
      expect(onB.length, 1);
      expect(onB.single.id, _prayerId);
      expect(onB.single.title, initial.title);
      expect(onB.single.prayerText, initial.prayerText);
      expect(onB.single.basedOnId, isNull);
      expect(onB.single.editorialStatus, PrayerEditorialStatus.own);
      expect(onB.single.licenseStatus, PrayerLicenseStatus.ownContent);
      expect(onB.single.sourceReferences.length, 1);

      await b.prayers.savePersonalArticle(
        buildPersonalPrayer(
          title: 'Đã sửa trên iOS',
          prayerText: 'Nội dung đã sửa trên iOS.',
        ),
      );
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final onA = await a.prayers.personalArticles();
      expect(onA.single.title, 'Đã sửa trên iOS');
      expect(onA.single.prayerText, 'Nội dung đã sửa trên iOS.');
      expect(remote.records[vaultKey]![recordId]!.revision, greaterThan(1));
      expect(remote.records[vaultKey]![recordId]!.deletedAt, isNull);

      await a.close();
      await b.close();
    },
  );

  test(
    'xóa mềm bài văn khấn riêng lan tombstone sang thiết bị khác',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );

      await a.prayers.savePersonalArticle(buildPersonalPrayer());
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect((await b.prayers.personalArticles()).length, 1);

      await a.prayers.deletePersonalArticle(_prayerId);
      expect(await a.prayers.personalArticles(), isEmpty);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.prayer,
        _prayerId,
      );
      final remoteRecord =
          remote.records[remote.vaultKey(_uid, vaultId)]![recordId]!;
      expect(remoteRecord.deletedAt, isNotNull);
      expect(remoteRecord.tombstone, 1);

      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect(await b.prayers.personalArticles(), isEmpty);
      final dbB = await b.db.database;
      final rows = await dbB.query('prayer_personal_articles');
      expect(rows.length, 1);
      expect(rows.single['deleted_at'], isNotNull);
      final syncRow = await dbB.query(
        'firebase_sync_records',
        where: 'record_id = ?',
        whereArgs: <Object?>[recordId],
      );
      expect(syncRow.single['deleted_at'], isNotNull);

      await a.close();
      await b.close();
    },
  );

  test('bài văn khấn riêng hợp nhất ba chiều theo trường', () async {
    final remote = _FakeSyncRemote();
    final a = await createDevice(remote, uid: _uid);
    final b = await createDevice(remote);
    b.gateway.account = const FirebaseSyncAccount(
      uid: _uid,
      email: 'nguoi.dung@example.com',
      displayName: 'Thiết bị B',
    );

    await a.prayers.savePersonalArticle(buildPersonalPrayer());
    expect((await a.engine.sync()).state, FirebaseSyncState.synced);
    await shareVaultIdentity(a, b);
    expect((await b.engine.sync()).state, FirebaseSyncState.synced);

    final sameUpdatedAt = DateTime(2024, 5, 14).millisecondsSinceEpoch;
    final dbA = await a.db.database;
    final dbB = await b.db.database;
    await a.prayers.savePersonalArticle(
      buildPersonalPrayer(title: 'Sửa tiêu đề trên A'),
    );
    await dbA.update(
      'prayer_personal_articles',
      <String, Object?>{'updated_at': sameUpdatedAt},
      where: 'id = ?',
      whereArgs: <Object?>[_prayerId],
    );
    await b.prayers.savePersonalArticle(
      buildPersonalPrayer(prayerText: 'Sửa nội dung trên B'),
    );
    await dbB.update(
      'prayer_personal_articles',
      <String, Object?>{'updated_at': sameUpdatedAt},
      where: 'id = ?',
      whereArgs: <Object?>[_prayerId],
    );

    expect((await a.engine.sync()).state, FirebaseSyncState.synced);
    final mergedByB = await b.engine.sync();
    expect(mergedByB.state, FirebaseSyncState.synced);
    expect(mergedByB.conflictCount, 0);
    expect(await b.engine.conflicts(), isEmpty);
    final onB = await b.prayers.personalArticles();
    expect(onB.single.title, 'Sửa tiêu đề trên A');
    expect(onB.single.prayerText, 'Sửa nội dung trên B');

    expect((await a.engine.sync()).state, FirebaseSyncState.synced);
    final onA = await a.prayers.personalArticles();
    expect(onA.single.title, 'Sửa tiêu đề trên A');
    expect(onA.single.prayerText, 'Sửa nội dung trên B');

    await a.close();
    await b.close();
  });

  test(
    'bài văn khấn riêng xung đột cùng trường: lưu lịch sử, chọn theo (revision, deviceId), khôi phục',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );

      await a.prayers.savePersonalArticle(buildPersonalPrayer());
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);

      final sameUpdatedAt = DateTime(2024, 5, 14).millisecondsSinceEpoch;
      final dbA = await a.db.database;
      final dbB = await b.db.database;
      await a.prayers.savePersonalArticle(
        buildPersonalPrayer(title: 'Sửa trên A'),
      );
      await dbA.update(
        'prayer_personal_articles',
        <String, Object?>{'updated_at': sameUpdatedAt},
        where: 'id = ?',
        whereArgs: <Object?>[_prayerId],
      );
      await b.prayers.savePersonalArticle(
        buildPersonalPrayer(title: 'Sửa trên B'),
      );
      await dbB.update(
        'prayer_personal_articles',
        <String, Object?>{'updated_at': sameUpdatedAt},
        where: 'id = ?',
        whereArgs: <Object?>[_prayerId],
      );

      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final mergedByB = await b.engine.sync();
      expect(mergedByB.state, FirebaseSyncState.synced);
      final deviceA = (await a.storage.read(key: 'sync_device_id'))!;
      final deviceB = (await b.storage.read(key: 'sync_device_id'))!;
      expect(deviceA, isNot(deviceB));
      final winnerTitle =
          deviceA.compareTo(deviceB) > 0 ? 'Sửa trên A' : 'Sửa trên B';
      expect(
        (await b.prayers.personalArticles()).single.title,
        winnerTitle,
      );
      expect(mergedByB.conflictCount, greaterThan(0));

      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.prayer,
        _prayerId,
      );
      final conflicts = await b.engine.conflicts();
      expect(conflicts, isNotEmpty);
      expect(conflicts.first.recordId, recordId);
      expect(conflicts.first.conflictingFields, contains('title'));
      expect(conflicts.first.resolution, contains('merged_'));

      final history = await b.engine.historyFor(recordId);
      expect(history.length, greaterThanOrEqualTo(2));
      final localVersion = history.firstWhere(
        (entry) => entry.source == 'local',
      );
      await b.engine.restoreHistory(localVersion.id);
      expect(
        (await b.prayers.personalArticles()).single.title,
        'Sửa trên B',
      );

      await a.close();
      await b.close();
    },
  );

  test(
    'bài văn khấn riêng giữ nguyên khi offline, chưa cấu hình hoặc đăng xuất',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.prayers.savePersonalArticle(buildPersonalPrayer());

      remote.offline = true;
      final offline = await a.engine.sync();
      expect(offline.state, FirebaseSyncState.waitingForNetwork);
      expect(offline.pendingRecords, greaterThan(0));
      expect((await a.prayers.personalArticles()).length, 1);

      remote.offline = false;
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final vaultKey = remote.vaultKey(_uid, vaultId);
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.prayer,
        _prayerId,
      );
      final revision = remote.records[vaultKey]![recordId]!.revision;

      final signedOut = await a.engine.signOut();
      expect(signedOut.state, FirebaseSyncState.notSignedIn);
      await a.prayers.savePersonalArticle(
        buildPersonalPrayer(title: 'Sửa khi đăng xuất'),
      );
      expect(
        (await a.prayers.personalArticles()).single.title,
        'Sửa khi đăng xuất',
      );
      final signedIn = await a.engine.signInWithGoogle();
      expect(signedIn.state, FirebaseSyncState.synced);
      expect(
        remote.records[vaultKey]![recordId]!.revision,
        greaterThan(revision),
      );
      expect(
        (await a.prayers.personalArticles()).single.title,
        'Sửa khi đăng xuất',
      );

      final notConfigured = await createDevice(
        remote,
        config: const FirebaseClientConfig(
          projectId: '',
          apiKey: '',
          appId: '',
          messagingSenderId: '',
        ),
      );
      await notConfigured.prayers.savePersonalArticle(
        buildPersonalPrayer(id: 'personal_offline'),
      );
      expect(
        (await notConfigured.engine.sync()).state,
        FirebaseSyncState.notConfigured,
      );
      final kept = await notConfigured.prayers.personalArticles();
      expect(kept.length, 1);
      expect(kept.single.id, 'personal_offline');

      await a.close();
      await notConfigured.close();
    },
  );

  test(
    'xoay khóa vault: mã hóa lại mọi bản ghi, envelope thiết bị, lịch sử và thiết bị thu hồi',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );
      final c = await createDevice(remote);
      c.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị C',
      );

      await a.events.save(buildEvent(title: 'Sự kiện trước xoay khóa'));
      await a.notes.save(buildNote(content: 'Ghi chú trước xoay khóa'));
      await a.prayers.savePersonalArticle(buildPersonalPrayer());
      final dbA = await a.db.database;
      await dbA.insert('reminders', <String, Object?>{
        'id': 'reminder_$_eventId',
        'event_id': _eventId,
        'event_source': 'personal',
        'minutes_before': 1440,
        'scheduled_at': 1715472000000,
        'notification_id': 12345,
        'is_enabled': 1,
        'created_at': 1715460000000,
      });
      await dbA.insert('prayer_favorites', <String, Object?>{
        'article_id': 'prayer-rotate-1',
        'created_at': 1000,
      });
      await dbA.insert('prayer_history', <String, Object?>{
        'article_id': 'prayer-rotate-1',
        'last_read_at': 2000,
        'read_count': 2,
      });
      a.settings.values['fontScale'] = 1.3;

      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final vaultKey = remote.vaultKey(_uid, vaultId);
      final oldKeyBase64 = (await a.storage.read(key: 'sync_vault_key'))!;
      final oldKey = base64.decode(oldKeyBase64);
      final beforeRecords = Map<String, SyncRemoteRecord>.from(
        remote.records[vaultKey]!,
      );
      expect(beforeRecords.length, greaterThanOrEqualTo(7));
      final vaultBefore = await a.engine.vaultInfo();
      expect(vaultBefore!.keyEnvelopeVersion, 1);
      final oldVaultEnvelope = jsonEncode(vaultBefore.keyEnvelope);

      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      await shareVaultIdentity(a, c);
      expect((await c.engine.sync()).state, FirebaseSyncState.synced);
      final deviceA = (await a.storage.read(key: 'sync_device_id'))!;
      final deviceB = (await b.storage.read(key: 'sync_device_id'))!;
      final deviceC = (await c.storage.read(key: 'sync_device_id'))!;
      await a.engine.revokeDevice(deviceC);
      final envelopeB = jsonEncode(
        remote.devices[vaultKey]![deviceB]!.keyEnvelope,
      );
      final envelopeC = remote.devices[vaultKey]![deviceC]!.keyEnvelope;
      final wrappedByC =
          remote.devices[vaultKey]![deviceC]!.keyEnvelopeWrappedBy;

      await a.engine.rotateVaultKey();

      final newKeyBase64 = (await a.storage.read(key: 'sync_vault_key'))!;
      expect(newKeyBase64, isNot(oldKeyBase64));
      final newKey = base64.decode(newKeyBase64);
      expect(newKey.length, 32);
      // Thu hồi thiết bị C ở trên đã tự động xoay khóa lần đầu (phiên bản 2);
      // lần xoay thủ công này là phiên bản 3.
      expect(await a.storage.read(key: 'sync_vault_key_version'), '3');

      final vaultAfter = await a.engine.vaultInfo();
      expect(vaultAfter!.keyEnvelopeVersion, 3);
      expect(jsonEncode(vaultAfter.keyEnvelope), isNot(oldVaultEnvelope));
      expect(vaultAfter.updatedAt, greaterThanOrEqualTo(vaultBefore.updatedAt));
      expect(vaultAfter.createdAt, vaultBefore.createdAt);
      expect(vaultAfter.createdByDeviceId, vaultBefore.createdByDeviceId);
      expect(vaultAfter.recoveryKeyEnvelope, vaultBefore.recoveryKeyEnvelope);

      final bucket = remote.records[vaultKey]!;
      expect(bucket.length, beforeRecords.length);
      final newCrypto = SyncRecordCrypto(vaultKeyBytes: newKey);
      final oldCrypto = SyncRecordCrypto(vaultKeyBytes: oldKey);
      final kinds = <String>{};
      for (final entry in beforeRecords.entries) {
        final before = entry.value;
        final after = bucket[entry.key]!;
        // Hai lần xoay khóa: lần tự động khi thu hồi thiết bị C và lần thủ công.
        expect(after.revision, before.revision + 2);
        expect(after.uuid, before.uuid);
        expect(after.recordType, before.recordType);
        expect(after.deletedAt, before.deletedAt);
        expect(after.tombstone, before.tombstone);
        expect(after.ciphertext, isNot(before.ciphertext));
        expect(after.cryptoVersion, firebaseSyncCryptoVersion);
        final plain = await newCrypto.decryptRecord(
          vaultId: vaultId,
          record: after,
        );
        expect(plain.recordId, entry.key);
        kinds.add(plain.recordType);
        if (plain.recordType == SyncRecordTypes.settings) {
          expect(plain.fields['fontScale'], 1.3);
        } else if (plain.recordType == SyncRecordTypes.reminder) {
          expect(plain.fields['minutes_before'], 1440);
        } else if (plain.recordType == SyncRecordTypes.favorite) {
          expect(plain.fields['article_id'], 'prayer-rotate-1');
        } else if (plain.recordType == SyncRecordTypes.history) {
          expect(plain.fields['read_count'], 2);
        } else if (plain.recordType == SyncRecordTypes.prayer) {
          expect(plain.fields['prayer_text'], isNotEmpty);
        }
        await expectLater(
          oldCrypto.decryptRecord(vaultId: vaultId, record: after),
          throwsA(isA<SyncCryptoException>()),
        );
      }
      expect(kinds, containsAll(SyncRecordTypes.all));

      final deviceBAfter = remote.devices[vaultKey]![deviceB]!;
      expect(
        jsonEncode(deviceBAfter.keyEnvelope),
        isNot(envelopeB),
      );
      expect(deviceBAfter.keyEnvelopeWrappedBy, deviceA);
      final deviceCAfter = remote.devices[vaultKey]![deviceC]!;
      expect(jsonEncode(deviceCAfter.keyEnvelope), jsonEncode(envelopeC));
      expect(deviceCAfter.keyEnvelopeWrappedBy, wrappedByC);
      expect(deviceCAfter.revokedAt, isNotNull);

      expect((await c.engine.sync()).state, FirebaseSyncState.permissionError);
      expect(await c.storage.read(key: 'sync_vault_key'), oldKeyBase64);
      await expectLater(
        oldCrypto.decryptRecord(
          vaultId: vaultId,
          record: bucket[SyncRecordTypes.recordIdFor(
            SyncRecordTypes.event,
            _eventId,
          )]!,
        ),
        throwsA(isA<SyncCryptoException>()),
      );

      final syncedB = await b.engine.sync();
      expect(syncedB.state, FirebaseSyncState.synced);
      expect(await b.storage.read(key: 'sync_vault_key'), newKeyBase64);
      expect(await b.storage.read(key: 'sync_vault_key_version'), '3');
      expect((await b.events.getAll()).first.title, 'Sự kiện trước xoay khóa');

      await b.events.save(buildEvent(title: 'Sửa sau xoay khóa'));
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect((await a.events.getAll()).first.title, 'Sửa sau xoay khóa');

      final eventRecordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.event,
        _eventId,
      );
      final eventBeforeRevision = beforeRecords[eventRecordId]!.revision;
      final history = await a.engine.historyFor(eventRecordId);
      final rotationEntry = history.firstWhere(
        (entry) =>
            entry.source == 'rotation' && entry.revision == eventBeforeRevision,
      );
      expect(rotationEntry.fields['title'], 'Sự kiện trước xoay khóa');
      await a.engine.restoreHistory(rotationEntry.id);
      expect((await a.events.getAll()).first.title, 'Sự kiện trước xoay khóa');
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final restoredRemote = remote.records[vaultKey]![eventRecordId]!;
      expect(restoredRemote.revision, greaterThan(eventBeforeRevision + 1));
      expect(restoredRemote.cryptoVersion, firebaseSyncCryptoVersion);
      final restoredPlain = await newCrypto.decryptRecord(
        vaultId: vaultId,
        record: restoredRemote,
      );
      expect(restoredPlain.fields['title'], 'Sự kiện trước xoay khóa');

      await a.close();
      await b.close();
      await c.close();
    },
  );

  test(
    'xoay khóa vault mã hóa lại bản ghi AAD v1 cũ sang AAD v2',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Bản ghi cũ'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final oldKeyBase64 = (await a.storage.read(key: 'sync_vault_key'))!;
      final oldKey = base64.decode(oldKeyBase64);
      final bucket = remote.records[remote.vaultKey(_uid, vaultId)]!;
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.event,
        _eventId,
      );
      final current = SyncRecordCrypto(vaultKeyBytes: oldKey);
      final before = bucket[recordId]!;
      expect(before.cryptoVersion, firebaseSyncCryptoVersion);
      final plain = await current.decryptRecord(
        vaultId: vaultId,
        record: before,
      );
      // Mô phỏng bản ghi cũ trước khi nâng AAD: mã hóa bằng v1, cùng khóa.
      final legacy = SyncRecordCrypto(
        vaultKeyBytes: oldKey,
        random: Random(62),
        cryptoVersion: firebaseSyncCryptoVersionAesGcmV1,
      );
      bucket[recordId] = await legacy.encryptRecord(
        vaultId: vaultId,
        record: plain,
        revision: before.revision,
        updatedAt: before.updatedAt,
        deviceId: before.deviceId,
      );
      expect(bucket[recordId]!.cryptoVersion, 'aes-256-gcm-v1');

      await a.engine.rotateVaultKey();

      final newKeyBase64 = (await a.storage.read(key: 'sync_vault_key'))!;
      expect(newKeyBase64, isNot(oldKeyBase64));
      final newKey = base64.decode(newKeyBase64);
      final newCrypto = SyncRecordCrypto(vaultKeyBytes: newKey);
      final oldCrypto = SyncRecordCrypto(vaultKeyBytes: oldKey);
      final rotated = bucket[recordId]!;
      expect(rotated.cryptoVersion, firebaseSyncCryptoVersion);
      expect(rotated.revision, before.revision + 1);
      final rotatedPlain = await newCrypto.decryptRecord(
        vaultId: vaultId,
        record: rotated,
      );
      expect(rotatedPlain.fields['title'], 'Bản ghi cũ');
      await expectLater(
        oldCrypto.decryptRecord(vaultId: vaultId, record: rotated),
        throwsA(isA<SyncCryptoException>()),
      );
      await expectLater(
        newCrypto.decryptRecord(
          vaultId: vaultId,
          record: _remoteWith(rotated, revision: rotated.revision + 1),
        ),
        throwsA(isA<SyncCryptoException>()),
      );
      await a.close();
    },
  );

  test(
    'xoay khóa vault mất mạng giữa chừng: giữ dữ liệu local và tự hoàn tất khi đồng bộ lại',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Trước khi mất mạng'));
      await a.notes.save(buildNote(content: 'Ghi chú trước khi mất mạng'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final vaultKey = remote.vaultKey(_uid, vaultId);
      final oldKeyBase64 = (await a.storage.read(key: 'sync_vault_key'))!;

      remote.offline = true;
      await expectLater(
        a.engine.rotateVaultKey(),
        throwsA(isA<FirebaseSyncException>()),
      );
      expect((await a.events.getAll()).first.title, 'Trước khi mất mạng');
      expect(
        (await a.notes.getAll()).first.content,
        'Ghi chú trước khi mất mạng',
      );
      expect(await a.storage.read(key: 'sync_vault_key'), oldKeyBase64);
      remote.offline = false;
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);

      remote.failOn('putRecord', occurrence: 2);
      await expectLater(
        a.engine.rotateVaultKey(),
        throwsA(isA<FirebaseSyncException>()),
      );
      expect((await a.events.getAll()).first.title, 'Trước khi mất mạng');
      expect(
        (await a.notes.getAll()).first.content,
        'Ghi chú trước khi mất mạng',
      );
      expect(await a.storage.read(key: 'sync_vault_key'), oldKeyBase64);
      expect((await a.engine.vaultInfo())!.keyEnvelopeVersion, 1);

      await a.events.save(buildEvent(title: 'Sửa khi chưa hoàn tất xoay khóa'));
      final resumed = await a.engine.sync();
      expect(resumed.state, FirebaseSyncState.synced);
      final secondKeyBase64 = (await a.storage.read(key: 'sync_vault_key'))!;
      expect(secondKeyBase64, isNot(oldKeyBase64));
      expect(await a.storage.read(key: 'sync_vault_key_version'), '2');
      expect((await a.engine.vaultInfo())!.keyEnvelopeVersion, 2);
      expect(
        (await a.events.getAll()).first.title,
        'Sửa khi chưa hoàn tất xoay khóa',
      );
      expect(
        (await a.notes.getAll()).first.content,
        'Ghi chú trước khi mất mạng',
      );
      final secondKey = base64.decode(secondKeyBase64);
      final secondCrypto = SyncRecordCrypto(vaultKeyBytes: secondKey);
      final bucket = remote.records[vaultKey]!;
      for (final record in bucket.values) {
        final plain = await secondCrypto.decryptRecord(
          vaultId: vaultId,
          record: record,
        );
        expect(plain.recordId, record.recordId);
      }
      final eventRecordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.event,
        _eventId,
      );
      expect(bucket[eventRecordId]!.revision, greaterThanOrEqualTo(3));
      final eventPlain = await secondCrypto.decryptRecord(
        vaultId: vaultId,
        record: bucket[eventRecordId]!,
      );
      expect(eventPlain.fields['title'], 'Sửa khi chưa hoàn tất xoay khóa');

      remote.failOn('writeVault');
      await expectLater(
        a.engine.rotateVaultKey(),
        throwsA(isA<FirebaseSyncException>()),
      );
      expect(
        (await a.events.getAll()).first.title,
        'Sửa khi chưa hoàn tất xoay khóa',
      );
      expect(
        (await a.notes.getAll()).first.content,
        'Ghi chú trước khi mất mạng',
      );
      expect(await a.storage.read(key: 'sync_vault_key'), secondKeyBase64);
      expect((await a.engine.vaultInfo())!.keyEnvelopeVersion, 2);

      final resumedAgain = await a.engine.sync();
      expect(resumedAgain.state, FirebaseSyncState.synced);
      final thirdKeyBase64 = (await a.storage.read(key: 'sync_vault_key'))!;
      expect(thirdKeyBase64, isNot(secondKeyBase64));
      expect(await a.storage.read(key: 'sync_vault_key_version'), '3');
      expect((await a.engine.vaultInfo())!.keyEnvelopeVersion, 3);
      expect(
        (await a.events.getAll()).first.title,
        'Sửa khi chưa hoàn tất xoay khóa',
      );
      expect(
        (await a.notes.getAll()).first.content,
        'Ghi chú trước khi mất mạng',
      );
      final thirdCrypto = SyncRecordCrypto(
        vaultKeyBytes: base64.decode(thirdKeyBase64),
      );
      for (final record in bucket.values) {
        final plain = await thirdCrypto.decryptRecord(
          vaultId: vaultId,
          record: record,
        );
        expect(plain.recordId, record.recordId);
      }

      await a.close();
    },
  );

  test(
    'thu hồi thiết bị tự xoay khóa vault: B không giải mã dữ liệu mới, không ghi đè khóa/envelope, thiết bị mới nhận khóa',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Dữ liệu trước thu hồi'));
      await a.notes.save(buildNote(content: 'Ghi chú trước thu hồi'));
      await a.prayers.savePersonalArticle(buildPersonalPrayer());
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);

      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final vaultKey = remote.vaultKey(_uid, vaultId);
      final deviceA = (await a.storage.read(key: 'sync_device_id'))!;
      final oldKeyBase64 = (await a.storage.read(key: 'sync_vault_key'))!;
      final oldKey = base64.decode(oldKeyBase64);
      final oldCrypto = SyncRecordCrypto(vaultKeyBytes: oldKey);
      final vaultBefore = await a.engine.vaultInfo();
      expect(vaultBefore!.keyEnvelopeVersion, 1);

      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );
      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      final deviceB = (await b.storage.read(key: 'sync_device_id'))!;
      final envelopeBBefore = jsonEncode(
        remote.devices[vaultKey]![deviceB]!.keyEnvelope,
      );
      final oldVaultEnvelope = jsonEncode(
        remote.vaults[vaultKey]!.keyEnvelope,
      );

      await a.engine.revokeDevice(deviceB);

      final vaultAfterRevoke = await a.engine.vaultInfo();
      expect(vaultAfterRevoke!.keyEnvelopeVersion, 2);
      expect(
        jsonEncode(vaultAfterRevoke.keyEnvelope),
        isNot(oldVaultEnvelope),
      );
      expect(
        vaultAfterRevoke.updatedAt,
        greaterThanOrEqualTo(vaultBefore.updatedAt),
      );
      expect(remote.vaults[vaultKey]!.keyEnvelopeVersion, 2);
      expect(
        remote.vaults[vaultKey]!.recoveryKeyEnvelope,
        vaultBefore.recoveryKeyEnvelope,
      );
      final newKeyBase64 = (await a.storage.read(key: 'sync_vault_key'))!;
      expect(newKeyBase64, isNot(oldKeyBase64));
      final newKey = base64.decode(newKeyBase64);
      expect(newKey.length, 32);
      expect(await a.storage.read(key: 'sync_vault_key_version'), '2');
      final newCrypto = SyncRecordCrypto(vaultKeyBytes: newKey);

      final revokedB = remote.devices[vaultKey]![deviceB]!;
      expect(revokedB.revokedAt, isNotNull);
      expect(jsonEncode(revokedB.keyEnvelope), envelopeBBefore);
      expect(remote.devices[vaultKey]![deviceA]!.keyEnvelopeWrappedBy, deviceA);
      expect(
        jsonEncode(remote.devices[vaultKey]![deviceA]!.keyEnvelope),
        isNot(envelopeBBefore),
      );
      expect(await b.storage.read(key: 'sync_vault_key'), oldKeyBase64);
      expect(await b.storage.read(key: 'sync_vault_key_version'), '1');

      final eventRecordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.event,
        _eventId,
      );
      final bucket = remote.records[vaultKey]!;
      for (final record in bucket.values) {
        final plain = await newCrypto.decryptRecord(
          vaultId: vaultId,
          record: record,
        );
        expect(plain.recordId, record.recordId);
        await expectLater(
          oldCrypto.decryptRecord(vaultId: vaultId, record: record),
          throwsA(isA<SyncCryptoException>()),
        );
      }

      await a.events.save(buildEvent(title: 'Dữ liệu mới sau thu hồi'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final newRecord = bucket[eventRecordId]!;
      final newPlain = await newCrypto.decryptRecord(
        vaultId: vaultId,
        record: newRecord,
      );
      expect(newPlain.fields['title'], 'Dữ liệu mới sau thu hồi');
      await expectLater(
        oldCrypto.decryptRecord(vaultId: vaultId, record: newRecord),
        throwsA(isA<SyncCryptoException>()),
      );

      // B bị thu hồi: không đồng bộ được và không ghi đè khóa/envelope.
      final vaultRemoteBefore = jsonEncode(remote.vaults[vaultKey]!.toMap());
      final deviceBBefore = jsonEncode(
        remote.devices[vaultKey]![deviceB]!.toMap(),
      );
      final devicesAllBefore = jsonEncode(
        remote.devices[vaultKey]!.values
            .map((device) => device.toMap())
            .toList(growable: false),
      );
      expect(
        (await b.engine.sync()).state,
        FirebaseSyncState.permissionError,
      );
      await expectLater(
        b.engine.rotateVaultKey(),
        throwsA(isA<FirebaseSyncException>()),
      );
      await expectLater(
        b.engine.createLinkCode(),
        throwsA(isA<FirebaseSyncException>()),
      );
      expect(jsonEncode(remote.vaults[vaultKey]!.toMap()), vaultRemoteBefore);
      expect(
        jsonEncode(remote.devices[vaultKey]![deviceB]!.toMap()),
        deviceBBefore,
      );
      expect(
        jsonEncode(
          remote.devices[vaultKey]!.values
              .map((device) => device.toMap())
              .toList(growable: false),
        ),
        devicesAllBefore,
      );
      expect(await b.storage.read(key: 'sync_vault_key'), oldKeyBase64);
      expect((await b.events.getAll()).first.title, 'Dữ liệu trước thu hồi');
      expect((await b.notes.getAll()).first.content, 'Ghi chú trước thu hồi');

      // Thiết bị mới liên kết bằng mã liên kết nhận khóa mới.
      final linkCode = await a.engine.createLinkCode();
      final c = await createDevice(remote);
      c.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị C',
      );
      final request = await c.engine.requestLinkJoin(
        linkCode.code,
        deviceName: 'Thiết bị C',
      );
      expect(await a.engine.approvePendingLinkJoins(), 1);
      expect(await c.engine.completeLinkJoin(request), isTrue);
      expect((await c.engine.sync()).state, FirebaseSyncState.synced);
      expect(await c.storage.read(key: 'sync_vault_key'), newKeyBase64);
      expect(await c.storage.read(key: 'sync_vault_key_version'), '2');
      expect((await c.events.getAll()).first.title, 'Dữ liệu mới sau thu hồi');
      await c.events.save(buildEvent(title: 'Dữ liệu từ thiết bị C'));
      expect((await c.engine.sync()).state, FirebaseSyncState.synced);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect((await a.events.getAll()).first.title, 'Dữ liệu từ thiết bị C');

      // Thiết bị mới khôi phục bằng khóa khôi phục (tạo sau khi xoay) nhận
      // khóa mới.
      final recoveryKey = await a.engine.rotateRecoveryKey();
      final d = await createDevice(remote);
      d.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị D',
      );
      await d.engine.recoverWithRecoveryKey(
        recoveryKey,
        deviceName: 'Thiết bị D',
      );
      expect((await d.engine.sync()).state, FirebaseSyncState.synced);
      expect(await d.storage.read(key: 'sync_vault_key'), newKeyBase64);
      expect(await d.storage.read(key: 'sync_vault_key_version'), '2');
      expect((await d.events.getAll()).first.title, 'Dữ liệu từ thiết bị C');

      await a.close();
      await b.close();
      await c.close();
      await d.close();
    },
  );

  test(
    'thu hồi thiết bị mất mạng giữa chừng: giữ dữ liệu local và tự hoàn tất xoay khóa khi đồng bộ lại',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Trước thu hồi'));
      await a.notes.save(buildNote(content: 'Ghi chú trước thu hồi'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final vaultKey = remote.vaultKey(_uid, vaultId);
      final oldKeyBase64 = (await a.storage.read(key: 'sync_vault_key'))!;
      final oldKey = base64.decode(oldKeyBase64);
      final oldCrypto = SyncRecordCrypto(vaultKeyBytes: oldKey);

      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );
      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      final deviceB = (await b.storage.read(key: 'sync_device_id'))!;
      final bucket = remote.records[vaultKey]!;
      expect(bucket.length, greaterThanOrEqualTo(2));

      remote.offline = true;
      await expectLater(
        a.engine.revokeDevice(deviceB),
        throwsA(isA<FirebaseSyncException>()),
      );
      expect((await a.events.getAll()).first.title, 'Trước thu hồi');
      expect(await a.storage.read(key: 'sync_vault_key'), oldKeyBase64);
      expect(remote.devices[vaultKey]![deviceB]!.revokedAt, isNull);
      remote.offline = false;
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);

      remote.failOn('putRecord', occurrence: 2);
      await expectLater(
        a.engine.revokeDevice(deviceB),
        throwsA(isA<FirebaseSyncException>()),
      );
      expect(remote.devices[vaultKey]![deviceB]!.revokedAt, isNotNull);
      expect((await a.events.getAll()).first.title, 'Trước thu hồi');
      expect(
        (await a.notes.getAll()).first.content,
        'Ghi chú trước thu hồi',
      );
      expect(await a.storage.read(key: 'sync_vault_key'), oldKeyBase64);
      expect((await a.engine.vaultInfo())!.keyEnvelopeVersion, 1);
      expect(
        await a.storage.read(key: 'sync_vault_key_rotation_pending'),
        isNotNull,
      );

      remote.offline = true;
      await a.events.save(buildEvent(title: 'Sửa khi mất mạng'));
      final waiting = await a.engine.sync();
      expect(waiting.state, FirebaseSyncState.waitingForNetwork);
      expect((await a.events.getAll()).first.title, 'Sửa khi mất mạng');
      expect(await a.storage.read(key: 'sync_vault_key'), oldKeyBase64);

      remote.offline = false;
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final newKeyBase64 = (await a.storage.read(key: 'sync_vault_key'))!;
      expect(newKeyBase64, isNot(oldKeyBase64));
      expect(await a.storage.read(key: 'sync_vault_key_version'), '2');
      expect((await a.engine.vaultInfo())!.keyEnvelopeVersion, 2);
      expect(
        await a.storage.read(key: 'sync_vault_key_rotation_pending'),
        isNull,
      );
      expect((await a.events.getAll()).first.title, 'Sửa khi mất mạng');
      expect(
        (await a.notes.getAll()).first.content,
        'Ghi chú trước thu hồi',
      );
      final newCrypto = SyncRecordCrypto(
        vaultKeyBytes: base64.decode(newKeyBase64),
      );
      for (final record in bucket.values) {
        final plain = await newCrypto.decryptRecord(
          vaultId: vaultId,
          record: record,
        );
        expect(plain.recordId, record.recordId);
      }
      final eventRecordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.event,
        _eventId,
      );
      final eventPlain = await newCrypto.decryptRecord(
        vaultId: vaultId,
        record: bucket[eventRecordId]!,
      );
      expect(eventPlain.fields['title'], 'Sửa khi mất mạng');
      await expectLater(
        oldCrypto.decryptRecord(
          vaultId: vaultId,
          record: bucket[eventRecordId]!,
        ),
        throwsA(isA<SyncCryptoException>()),
      );

      expect(remote.devices[vaultKey]![deviceB]!.revokedAt, isNotNull);
      expect(
        (await b.engine.sync()).state,
        FirebaseSyncState.permissionError,
      );
      expect(await b.storage.read(key: 'sync_vault_key'), oldKeyBase64);

      await a.close();
      await b.close();
    },
  );

  test(
    'nhật ký hoạt động đồng bộ: lưu lần đồng bộ, lỗi phân loại và chẩn đoán không chứa khóa',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Nội dung riêng tư'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);

      var diagnostics = await a.engine.diagnostics();
      expect(diagnostics.status.state, FirebaseSyncState.synced);
      expect(diagnostics.status.lastSyncAt, isNotNull);
      expect(diagnostics.status.pendingRecords, 0);
      expect(diagnostics.status.conflictCount, 0);
      expect(diagnostics.vaultCount, 1);
      expect(diagnostics.deviceCount, 1);
      expect(diagnostics.currentDeviceId, isNotNull);
      expect(diagnostics.currentDeviceName, isNotNull);
      expect(diagnostics.appCheckEnabled, isTrue);
      expect(diagnostics.appCheckDebug, isFalse);
      expect(diagnostics.activity, isNotEmpty);
      expect(diagnostics.activity.first.state, FirebaseSyncState.synced);
      expect(diagnostics.activity.first.isSuccess, isTrue);
      expect(diagnostics.recentErrors, isEmpty);

      remote.nextError = const _FakeFirebaseError('permission-denied');
      expect(
        (await a.engine.sync()).state,
        FirebaseSyncState.permissionError,
      );
      remote.offline = true;
      expect(
        (await a.engine.sync()).state,
        FirebaseSyncState.waitingForNetwork,
      );
      remote.offline = false;

      diagnostics = await a.engine.diagnostics();
      expect(
        diagnostics.activity.first.state,
        FirebaseSyncState.waitingForNetwork,
      );
      expect(diagnostics.activity.first.isWarning, isTrue);
      final permission = diagnostics.activity.firstWhere(
        (entry) => entry.state == FirebaseSyncState.permissionError,
      );
      expect(permission.isError, isTrue);
      expect(permission.category, 'permission');
      expect(permission.categoryLabel, 'Quyền truy cập');
      expect(diagnostics.recentErrors.first.category, 'permission');
      expect(diagnostics.recentErrors.first.message, isNotNull);

      final vaultKey = (await a.storage.read(key: 'sync_vault_key'))!;
      final identitySeed = (await a.storage.read(key: 'sync_identity_seed'))!;
      final report = diagnostics.toDiagnosticText();
      expect(report, contains('Chẩn đoán đồng bộ Firebase'));
      expect(report, contains('Trạng thái: Chờ Internet'));
      expect(report, contains('Bản ghi chờ đẩy:'));
      expect(report, contains('Xung đột đã ghi:'));
      expect(report, contains('Số vault: 1'));
      expect(report, contains('Thiết bị hiện tại:'));
      expect(
        report,
        contains('App Check: Đang bật (Play Integrity/DeviceCheck)'),
      );
      expect(report, contains('Lỗi quyền truy cập'));
      expect(report, contains('Quyền truy cập'));
      expect(report, isNot(contains(vaultKey)));
      expect(report, isNot(contains(identitySeed)));
      expect(report, isNot(contains('Nội dung riêng tư')));

      const debugDiagnostics = FirebaseSyncDiagnostics(
        status: FirebaseSyncStatus(
          state: FirebaseSyncState.synced,
          configured: true,
        ),
        activity: <SyncActivityEntry>[],
        vaultCount: 1,
        deviceCount: 1,
        currentDeviceId: 'abcdef123456',
        currentDeviceName: null,
        appCheckEnabled: true,
        appCheckDebug: true,
        generatedAt: 0,
      );
      expect(debugDiagnostics.appCheckLabel, 'Đang bật (debug provider)');
      expect(debugDiagnostics.currentDeviceLabel, 'Thiết bị abcdef');

      await a.engine.deleteAccountAndCloudData();
      diagnostics = await a.engine.diagnostics();
      expect(diagnostics.activity, isEmpty);
      expect(diagnostics.vaultCount, 0);
      expect(diagnostics.currentDeviceId, isNull);

      await a.close();
    },
  );

  test(
    'nhiều vault: tạo, chọn, đổi tên, xóa và mỗi vault có khóa/bản ghi riêng',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Dữ liệu vault 1'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);

      final vault1 = (await a.storage.read(key: 'sync_vault_id'))!;
      final key1 = (await a.storage.read(key: 'sync_vault_key'))!;
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.event,
        _eventId,
      );
      var vaults = await a.engine.listVaults();
      expect(vaults.length, 1);
      expect(vaults.single.vaultId, vault1);
      expect(vaults.single.isCurrent, isTrue);
      expect(vaults.single.hasLocalKey, isTrue);
      expect(vaults.single.displayName, 'Vault chính');
      expect(remote.vaults[remote.vaultKey(_uid, vault1)]!.name, '');

      final room = await a.engine.createVault('Gia đình');
      expect(room.name, 'Gia đình');
      expect(room.isCurrent, isTrue);
      expect(await a.storage.read(key: 'sync_vault_id'), room.vaultId);
      final key2 = (await a.storage.read(key: 'sync_vault_key'))!;
      expect(key2, isNot(key1));
      expect((await a.engine.vaultInfo())!.name, 'Gia đình');
      vaults = await a.engine.listVaults();
      expect(vaults.length, 2);
      expect(vaults.first.vaultId, room.vaultId);
      expect(vaults.first.isCurrent, isTrue);
      expect(vaults.first.deviceCount, 1);
      expect(
        vaults.any(
          (vault) =>
              vault.vaultId == vault1 && !vault.isCurrent && vault.hasLocalKey,
        ),
        isTrue,
      );

      await a.events.save(buildEvent(title: 'Dữ liệu vault 2'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vault1Key = remote.vaultKey(_uid, vault1);
      final vault2Key = remote.vaultKey(_uid, room.vaultId);
      final bucket1 = remote.records[vault1Key]!;
      final bucket2 = remote.records[vault2Key]!;
      expect(bucket1[recordId]!.revision, 1);
      expect(bucket2[recordId]!.revision, 1);
      final crypto1 = SyncRecordCrypto(vaultKeyBytes: base64.decode(key1));
      final crypto2 = SyncRecordCrypto(vaultKeyBytes: base64.decode(key2));
      expect(
        (await crypto1.decryptRecord(
          vaultId: vault1,
          record: bucket1[recordId]!,
        ))
            .fields['title'],
        'Dữ liệu vault 1',
      );
      expect(
        (await crypto2.decryptRecord(
          vaultId: room.vaultId,
          record: bucket2[recordId]!,
        ))
            .fields['title'],
        'Dữ liệu vault 2',
      );

      remote.offline = true;
      await a.engine.selectVault(vault1);
      expect(await a.storage.read(key: 'sync_vault_id'), vault1);
      expect(await a.storage.read(key: 'sync_vault_key'), key1);
      vaults = await a.engine.listVaults();
      expect(vaults.length, 2);
      expect(vaults.first.vaultId, vault1);
      expect(vaults.first.isCurrent, isTrue);
      remote.offline = false;

      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect(bucket1[recordId]!.revision, 2);
      expect(bucket2[recordId]!.revision, 1);
      expect(
        (await crypto1.decryptRecord(
          vaultId: vault1,
          record: bucket1[recordId]!,
        ))
            .fields['title'],
        'Dữ liệu vault 2',
      );

      final roomInfoBefore = remote.vaults[vault2Key]!;
      await a.engine.renameVault(room.vaultId, 'Công việc');
      final roomInfoAfter = remote.vaults[vault2Key]!;
      expect(roomInfoAfter.name, 'Công việc');
      expect(roomInfoAfter.keyEnvelope, roomInfoBefore.keyEnvelope);
      expect(
          roomInfoAfter.keyEnvelopeVersion, roomInfoBefore.keyEnvelopeVersion);
      expect(roomInfoAfter.createdAt, roomInfoBefore.createdAt);
      vaults = await a.engine.listVaults();
      expect(
        vaults.firstWhere((vault) => vault.vaultId == room.vaultId).name,
        'Công việc',
      );

      remote.offline = true;
      await expectLater(
        a.engine.renameVault(room.vaultId, 'Khác'),
        throwsA(isA<FirebaseSyncException>()),
      );
      await expectLater(
        a.engine.deleteVault(room.vaultId, confirmed: true),
        throwsA(isA<FirebaseSyncException>()),
      );
      expect(remote.vaults[vault2Key], isNotNull);
      expect((await a.events.getAll()).first.title, 'Dữ liệu vault 2');
      remote.offline = false;

      await expectLater(
        a.engine.deleteVault(room.vaultId),
        throwsA(isA<FirebaseSyncException>()),
      );
      expect(remote.vaults[vault2Key], isNotNull);
      await a.engine.deleteVault(room.vaultId, confirmed: true);
      expect(remote.vaults[vault2Key], isNull);
      expect(remote.records[vault2Key], isNull);
      expect(remote.devices[vault2Key], isNull);
      expect(await a.storage.read(key: 'sync_vault_id'), vault1);
      final db = await a.db.database;
      expect(
        await db.query(
          'firebase_sync_records',
          where: 'vault_id = ?',
          whereArgs: <Object?>[room.vaultId],
        ),
        isEmpty,
      );
      expect(
        await db.query(
          'firebase_sync_records',
          where: 'vault_id = ?',
          whereArgs: <Object?>[vault1],
        ),
        isNotEmpty,
      );

      final temp = await a.engine.createVault('Tạm');
      expect(await a.storage.read(key: 'sync_vault_id'), temp.vaultId);
      await a.engine.deleteVault(temp.vaultId, confirmed: true);
      expect(await a.storage.read(key: 'sync_vault_id'), vault1);
      expect(remote.vaults[remote.vaultKey(_uid, temp.vaultId)], isNull);

      await a.close();
    },
  );

  test(
    'đồng bộ tăng dần: chỉ đọc thay đổi, định kỳ đọc đầy đủ và phát hiện tombstone',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Ban đầu'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect(remote.readRecordsCalls, 1);
      expect(remote.readRecordsSinceCalls, 0);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final db = await a.db.database;
      final checkpointRows = await db.query(
        'sync_metadata',
        where: 'key = ?',
        whereArgs: <Object?>['firebase_sync_checkpoint_$vaultId'],
      );
      expect(checkpointRows.length, 1);
      expect(checkpointRows.single['value'], contains('"updatedAt"'));

      final putsBefore = remote.putCalls;
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect(remote.readRecordsCalls, 1);
      expect(remote.readRecordsSinceCalls, 1);
      expect(remote.readRecordsSinceValues.last, greaterThan(0));
      expect(remote.putCalls, putsBefore);

      await a.events.save(buildEvent(title: 'Sửa local'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect(remote.readRecordsCalls, 1);
      expect(remote.readRecordsSinceCalls, 2);
      expect(remote.putCalls, greaterThan(putsBefore));

      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );
      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      final bReads = remote.readRecordsCalls;
      await b.events.save(buildEvent(title: 'Sửa B'));
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect(remote.readRecordsCalls, bReads);

      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect(remote.readRecordsCalls, bReads);
      expect((await a.events.getAll()).first.title, 'Sửa B');

      await b.events.softDelete((await b.events.getAll()).first);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect(await a.events.getAll(), isEmpty);

      final fullReadsBefore = remote.readRecordsCalls;
      for (var index = 0; index < 12; index++) {
        expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      }
      expect(remote.readRecordsCalls, greaterThan(fullReadsBefore));

      await a.close();
      await b.close();
    },
  );

  test(
    'mốc đồng bộ: A có đồng hồ nhanh hơn B vẫn nhận bản ghi B sửa',
    () async {
      final remote = _FakeSyncRemote();
      final base = DateTime.now();
      final timeA = base.add(const Duration(hours: 2));
      var timeB = base;
      final a = await createDevice(remote, uid: _uid, clock: () => timeA);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final b = await createDevice(remote, clock: () => timeB);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );
      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);

      await b.events.save(buildEvent(id: 'event-b', title: 'Của B'));
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      await a.events.save(buildEvent(title: 'Của A'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);

      timeB = DateTime.now().add(const Duration(seconds: 5));
      await b.events.save(buildEvent(id: 'event-b', title: 'B sửa sau'));
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);

      final fullReadsBefore = remote.readRecordsCalls;
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect(remote.readRecordsCalls, greaterThan(fullReadsBefore));
      final titles = (await a.events.getAll()).map((event) => event.title);
      expect(titles, contains('B sửa sau'));
      expect(titles, contains('Của A'));

      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final db = await a.db.database;
      final checkpointRows = await db.query(
        'sync_metadata',
        where: 'key = ?',
        whereArgs: <Object?>['firebase_sync_checkpoint_$vaultId'],
      );
      final checkpoint = checkpointRows.single['value']! as String;
      expect(checkpoint, contains('"revisions"'));
      expect(
        checkpoint,
        contains(SyncRecordTypes.recordIdFor(SyncRecordTypes.event, 'event-b')),
      );

      await a.close();
      await b.close();
    },
  );

  test(
    'mốc đồng bộ: A có đồng hồ chậm hơn B vẫn nhận bản ghi B sửa',
    () async {
      final remote = _FakeSyncRemote();
      final base = DateTime.now();
      final timeA = base.subtract(const Duration(hours: 2));
      var timeB = base;
      final a = await createDevice(remote, uid: _uid, clock: () => timeA);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final b = await createDevice(remote, clock: () => timeB);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );
      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);

      await b.events.save(buildEvent(id: 'event-b', title: 'Của B'));
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      await a.events.save(buildEvent(title: 'Của A'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);

      timeB = DateTime.now().add(const Duration(seconds: 5));
      await b.events.save(buildEvent(id: 'event-b', title: 'B sửa sau'));
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);

      final fullReadsBefore = remote.readRecordsCalls;
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect(remote.readRecordsCalls, greaterThan(fullReadsBefore));
      final titles = (await a.events.getAll()).map((event) => event.title);
      expect(titles, contains('B sửa sau'));
      expect(titles, contains('Của A'));

      await a.close();
      await b.close();
    },
  );

  test(
    'mốc đồng bộ: bản ghi sửa đúng bằng mốc vẫn được đọc tăng dần',
    () async {
      final remote = _FakeSyncRemote();
      final base = DateTime.now();
      final timeA = base;
      final timeB = base;
      final a = await createDevice(remote, uid: _uid, clock: () => timeA);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final b = await createDevice(remote, clock: () => timeB);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );
      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);

      await b.events.save(buildEvent(id: 'event-b', title: 'Trước mốc'));
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final boundary = timeB.millisecondsSinceEpoch;

      await b.events.save(buildEvent(id: 'event-b', title: 'Đúng mốc'));
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);

      final fullReadsBefore = remote.readRecordsCalls;
      final sinceBefore = remote.readRecordsSinceCalls;
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect(remote.readRecordsCalls, fullReadsBefore);
      expect(remote.readRecordsSinceCalls, sinceBefore + 1);
      expect(remote.readRecordsSinceValues.last, boundary);
      expect((await a.events.getAll()).first.title, 'Đúng mốc');

      await a.close();
      await b.close();
    },
  );

  test(
    'mốc đồng bộ: tắt mạng rồi bật lại không mất mốc, không bỏ sót cập nhật',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );
      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      await b.events.save(buildEvent(id: 'event-b', title: 'Của B'));
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);

      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final db = await a.db.database;
      final checkpointKey = 'firebase_sync_checkpoint_$vaultId';
      Future<String> checkpointValue() async {
        final rows = await db.query(
          'sync_metadata',
          where: 'key = ?',
          whereArgs: <Object?>[checkpointKey],
        );
        return rows.single['value']! as String;
      }

      final before = await checkpointValue();
      remote.offline = true;
      await a.events.save(buildEvent(title: 'A offline'));
      expect(
        (await a.engine.sync()).state,
        FirebaseSyncState.waitingForNetwork,
      );
      expect(await checkpointValue(), before);
      expect(
        (await a.events.getAll()).map((event) => event.title),
        contains('A offline'),
      );

      remote.offline = false;
      await b.events
          .save(buildEvent(id: 'event-b', title: 'B sửa sau offline'));
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final titles = (await a.events.getAll()).map((event) => event.title);
      expect(titles, contains('A offline'));
      expect(titles, contains('B sửa sau offline'));
      expect(await checkpointValue(), isNot(before));

      await a.close();
      await b.close();
    },
  );

  test(
    'mốc đồng bộ: lệch đồng hồ không hồi sinh tombstone',
    () async {
      final remote = _FakeSyncRemote();
      final base = DateTime.now();
      final timeA = base.add(const Duration(hours: 2));
      var timeB = base;
      final a = await createDevice(remote, uid: _uid, clock: () => timeA);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final b = await createDevice(remote, clock: () => timeB);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );
      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);

      final eventB = buildEvent(id: 'event-b', title: 'Của B');
      await b.events.save(eventB);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      await a.events.save(buildEvent(title: 'Của A'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);

      timeB = DateTime.now().add(const Duration(seconds: 10));
      await b.events.softDelete(eventB);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);

      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final key = remote.vaultKey(_uid, vaultId);
      final recordB = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.event,
        'event-b',
      );
      expect(remote.records[key]![recordB]!.deletedAt, isNotNull);
      expect(
        (await a.events.getAll()).map((event) => event.title),
        <String>['Của A'],
      );

      final putsBefore = remote.putCalls;
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect(remote.records[key]![recordB]!.deletedAt, isNotNull);
      expect(remote.putCalls, putsBefore);
      expect(
        (await a.events.getAll()).map((event) => event.title),
        <String>['Của A'],
      );

      await a.close();
      await b.close();
    },
  );

  test(
    'chống phát lại: bản cũ sau bản mới bị từ chối, giữ dữ liệu local và ghi lý do',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Phiên bản 1'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final bucket = remote.records[remote.vaultKey(_uid, vaultId)]!;
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.event,
        _eventId,
      );
      final oldRecord = bucket[recordId]!;
      await a.events.save(buildEvent(title: 'Phiên bản 2'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final newerRecord = bucket[recordId]!;
      expect(newerRecord.revision, greaterThan(oldRecord.revision));

      // Phát lại bản cũ trên máy chủ.
      bucket[recordId] = oldRecord;
      final result = await _syncUntilRejection(a.engine, previousCount: 0);
      expect(result.state, FirebaseSyncState.synced);
      expect((await a.events.getAll()).first.title, 'Phiên bản 2');
      final rejections = await a.engine.recentRejections();
      expect(rejections, isNotEmpty);
      expect(rejections.first.recordId, recordId);
      expect(rejections.first.reason, SyncRejectionReasons.revisionRegression);
      expect(rejections.first.remoteRevision, oldRecord.revision);
      expect(rejections.first.knownRevision, newerRecord.revision);
      final diagnostics = await a.engine.diagnostics();
      expect(diagnostics.rejections, isNotEmpty);
      expect(diagnostics.status.message, contains('từ chối'));
      final report = diagnostics.toDiagnosticText();
      expect(report, contains('Phát lại bản cũ'));
      expect(report, isNot(contains('Phiên bản 2')));
      final keyBase64 = (await a.storage.read(key: 'sync_vault_key'))!;
      expect(report, isNot(contains(keyBase64)));
      expect(report, isNot(contains('Phiên bản 1')));

      // Người dùng khôi phục bản hợp lệ từ lịch sử; bản cũ trên máy chủ được
      // thay bằng revision mới kế tiếp khi đồng bộ lại.
      final history = await a.engine.historyFor(recordId);
      final v1History = history.firstWhere(
        (entry) => entry.fields['title'] == 'Phiên bản 1',
      );
      await a.engine.restoreHistory(v1History.id);
      expect((await a.events.getAll()).first.title, 'Phiên bản 1');
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect(bucket[recordId]!.revision, oldRecord.revision + 1);
      final crypto = SyncRecordCrypto(
        vaultKeyBytes: base64.decode(keyBase64),
      );
      final healed = await crypto.decryptRecord(
        vaultId: vaultId,
        record: bucket[recordId]!,
      );
      expect(healed.fields['title'], 'Phiên bản 1');

      await a.close();
    },
  );

  test(
    'chống sửa metadata: updatedAt/deletedAt lùi, revision nhảy bậc và tombstone bị hồi sinh',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Đang hoạt động'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final bucket = remote.records[remote.vaultKey(_uid, vaultId)]!;
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.event,
        _eventId,
      );
      final original = bucket[recordId]!;

      bucket[recordId] = _remoteWith(
        original,
        updatedAt: original.updatedAt - 1000,
      );
      await _syncUntilRejection(a.engine, previousCount: 0);
      var rejections = await a.engine.recentRejections();
      expect(
        rejections.first.reason,
        SyncRejectionReasons.updatedAtRegressed,
      );
      bucket[recordId] = original;

      var knownCount = rejections.length;
      bucket[recordId] = _remoteWith(
        original,
        revision: original.revision + 2,
      );
      await _syncUntilRejection(a.engine, previousCount: knownCount);
      rejections = await a.engine.recentRejections();
      expect(rejections.first.reason, SyncRejectionReasons.revisionJump);
      bucket[recordId] = original;

      knownCount = rejections.length;
      bucket[recordId] = _remoteWith(
        original,
        revision: original.revision + 1,
        updatedAt: original.updatedAt + 1000,
        deletedAt: original.updatedAt - 1000,
        overrideDeletedAt: true,
      );
      await _syncUntilRejection(a.engine, previousCount: knownCount);
      rejections = await a.engine.recentRejections();
      expect(rejections.first.reason, SyncRejectionReasons.deletedAtInvalid);
      expect((await a.events.getAll()).first.title, 'Đang hoạt động');
      bucket[recordId] = original;

      await a.events.softDelete((await a.events.getAll()).first);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      expect((await a.events.getAll()), isEmpty);
      expect(bucket[recordId]!.deletedAt, isNotNull);

      // Xóa rồi phát lại bản chưa xóa cũ → tombstone bị hồi sinh.
      knownCount = rejections.length;
      bucket[recordId] = original;
      await _syncUntilRejection(a.engine, previousCount: knownCount);
      rejections = await a.engine.recentRejections();
      expect(
        rejections.first.reason,
        SyncRejectionReasons.tombstoneResurrected,
      );
      expect(await a.events.getAll(), isEmpty);
      final history = await a.engine.historyFor(recordId);
      expect(
        history.any((entry) => entry.fields['deleted_at'] != null),
        isTrue,
      );

      await a.close();
    },
  );

  test(
    'sửa revision/metadata làm sai toàn vẹn bị từ chối và ghi lý do',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Gốc'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final bucket = remote.records[remote.vaultKey(_uid, vaultId)]!;
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.event,
        _eventId,
      );
      final original = bucket[recordId]!;
      bucket[recordId] = _remoteWith(
        original,
        revision: original.revision + 1,
        updatedAt: original.updatedAt + 1,
      );
      final result = await _syncUntilRejection(a.engine, previousCount: 0);
      expect(result.state, FirebaseSyncState.cryptoError);
      expect((await a.events.getAll()).first.title, 'Gốc');
      final rejections = await a.engine.recentRejections();
      expect(rejections.first.reason, SyncRejectionReasons.integrityFailed);
      final diagnostics = await a.engine.diagnostics();
      expect(diagnostics.status.state, FirebaseSyncState.cryptoError);
      expect(diagnostics.rejections, isNotEmpty);
      expect(diagnostics.toDiagnosticText(), contains('toàn vẹn'));
      await a.close();
    },
  );

  test(
    'nhiều thiết bị gửi lệch thứ tự: không từ chối nhầm và hợp nhất đúng',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      await a.events.save(buildEvent(title: 'Ban đầu'));
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final b = await createDevice(remote);
      b.gateway.account = const FirebaseSyncAccount(
        uid: _uid,
        email: 'nguoi.dung@example.com',
        displayName: 'Thiết bị B',
      );
      await shareVaultIdentity(a, b);
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      final vaultId = (await a.storage.read(key: 'sync_vault_id'))!;
      final bucket = remote.records[remote.vaultKey(_uid, vaultId)]!;
      final recordId = SyncRecordTypes.recordIdFor(
        SyncRecordTypes.event,
        _eventId,
      );

      // A sửa và đồng bộ trước; B vẫn giữ revision cũ rồi mới sửa và đồng bộ.
      await a.events.save(
        buildEvent(title: 'Sửa A').copyWith(updatedAt: DateTime(2024, 5, 14)),
      );
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final afterA = bucket[recordId]!;
      await b.events.save(
        buildEvent(title: 'Sửa B').copyWith(
          updatedAt: DateTime(2024, 5, 14),
          description: 'Mô tả thêm từ B',
        ),
      );
      expect((await b.engine.sync()).state, FirebaseSyncState.synced);
      expect(bucket[recordId]!.revision, afterA.revision + 1);
      expect((await a.engine.sync()).state, FirebaseSyncState.synced);
      final merged = (await a.events.getAll()).first.title;
      expect(merged, anyOf('Sửa A', 'Sửa B'));
      expect((await b.events.getAll()).first.title, merged);
      expect(await a.engine.recentRejections(), isEmpty);
      expect(await b.engine.recentRejections(), isEmpty);

      await a.close();
      await b.close();
    },
  );

  test('cấu hình client Firebase thiếu trường thì chưa sẵn sàng', () {
    const complete = FirebaseClientConfig(
      projectId: 'lich-viet',
      apiKey: 'api-key',
      appId: '1:123:android:abc',
      messagingSenderId: '123',
      iosAppId: '1:123:ios:abc',
    );
    expect(complete.isConfigured, isTrue);
    expect(complete.options.appId, isNotEmpty);
    expect(complete.options.projectId, 'lich-viet');
    expect(complete.useEmulator, isFalse);
    expect(complete.appCheckEnabled, isTrue);
    expect(complete.appCheckDebug, isFalse);

    const appCheckDisabled = FirebaseClientConfig(
      projectId: 'lich-viet',
      apiKey: 'api-key',
      appId: '1:123:android:abc',
      messagingSenderId: '123',
      appCheckEnabled: false,
      appCheckDebug: true,
    );
    expect(appCheckDisabled.appCheckEnabled, isFalse);
    expect(appCheckDisabled.appCheckDebug, isTrue);

    const missingSender = FirebaseClientConfig(
      projectId: 'lich-viet',
      apiKey: 'api-key',
      appId: '1:123:android:abc',
      messagingSenderId: '',
    );
    expect(missingSender.isConfigured, isFalse);

    final emulator = FirebaseClientConfig.demoForEmulator(
      host: '10.0.2.2',
      authPort: 9100,
      firestorePort: 8100,
    );
    expect(emulator.isConfigured, isTrue);
    expect(emulator.useEmulator, isTrue);
    expect(emulator.effectiveEmulatorHost, '10.0.2.2');
    expect(emulator.authEmulatorPort, 9100);
    expect(emulator.firestoreEmulatorPort, 8100);
    expect(emulator.options.projectId, 'demo-lichviet');
    expect(emulator.options.apiKey, isNotEmpty);
    expect(emulator.options.appId, isNotEmpty);
    expect(emulator.options.messagingSenderId, isNotEmpty);
    expect(emulator.appCheckEnabled, isFalse);
    expect(emulator.appCheckDebug, isFalse);
  });

  test(
    'thay đổi local phát tín hiệu tự đồng bộ cho sự kiện, ghi chú, nhắc, văn khấn, yêu thích, lịch sử, cài đặt',
    () async {
      final remote = _FakeSyncRemote();
      final a = await createDevice(remote, uid: _uid);
      var notifications = 0;
      final subscription = LocalDataChangeNotifier.instance.stream.listen((_) {
        notifications += 1;
      });
      addTearDown(subscription.cancel);
      Future<void> expectNotify(Future<void> Function() action) async {
        final before = notifications;
        await action();
        await Future<void>.delayed(Duration.zero);
        expect(notifications, greaterThan(before));
      }

      final event = buildEvent(title: 'Tự đồng bộ');
      await expectNotify(() => a.events.save(event));
      await expectNotify(() => a.events.softDelete(event));
      await expectNotify(() => a.events.restore(event));
      final note = buildNote(content: 'Ghi chú tự đồng bộ');
      await expectNotify(() => a.notes.save(note));
      await expectNotify(() => a.notes.softDelete(note));
      await expectNotify(() => a.prayers.toggleFavorite('prayer-1'));
      await expectNotify(() => a.prayers.recordRead('prayer-1'));
      final prayer = buildPersonalPrayer(id: 'personal_auto_sync');
      await expectNotify(() => a.prayers.savePersonalArticle(prayer));
      await expectNotify(() => a.prayers.deletePersonalArticle(prayer.id));

      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(settingsProvider.future);
      await expectNotify(
        () => container
            .read(settingsProvider.notifier)
            .saveSettings(AppSettings.defaults),
      );

      final scheduler = ReminderScheduler(
        a.db,
        a.events,
        notifications: const _NoopReminderNotifications(),
      );
      await expectNotify(() => scheduler.syncAll(enabled: false));

      await a.close();
    },
  );

  group('Tự đồng bộ sau khi dữ liệu local thay đổi', () {
    testWidgets(
      'lưu ghi chú local và gộp nhiều thay đổi liên tiếp thành một lần đồng bộ',
      (tester) async {
        final engine = await pumpAutoSyncWidget(tester);
        engine.syncCalls = 0;
        final appDb = AppDatabase(
          databasePath: ':memory:',
          databaseFactoryOverride: databaseFactoryFfi,
        );
        final notes = NotesRepository(appDb);
        await tester.runAsync(() async {
          await notes.save(buildNote(content: 'Ghi chú tự đồng bộ'));
        });
        await tester.pump();
        expect(engine.syncCalls, 0);

        LocalDataChangeNotifier.instance.notifyChanged();
        LocalDataChangeNotifier.instance.notifyChanged();
        await tester.pump(FirebaseSyncAutoSync.localChangeDebounce);
        await tester.pump();
        expect(engine.syncCalls, 1);
        expect(
          find.byKey(const ValueKey<String>('auto-sync-child')),
          findsOneWidget,
        );

        await disposeAutoSync(tester);
      },
    );

    testWidgets(
      'tắt mạng giữa chừng rồi bật lại: giữ dữ liệu local, thử lại sau backoff',
      (tester) async {
        final engine = await pumpAutoSyncWidget(tester);
        engine.syncCalls = 0;
        engine.nextState = FirebaseSyncState.waitingForNetwork;
        LocalDataChangeNotifier.instance.notifyChanged();
        await tester.pump(FirebaseSyncAutoSync.localChangeDebounce);
        await tester.pump();
        expect(engine.syncCalls, 1);
        expect(
          find.byKey(const ValueKey<String>('auto-sync-child')),
          findsOneWidget,
        );

        await tester.pump(const Duration(seconds: 14));
        expect(engine.syncCalls, 1);
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(engine.syncCalls, 2);

        await tester.pump(const Duration(seconds: 300));
        expect(engine.syncCalls, 2);
        await disposeAutoSync(tester);
      },
    );

    testWidgets('trở lại foreground đồng bộ ngay và hủy debounce đang chờ', (
      tester,
    ) async {
      final engine = await pumpAutoSyncWidget(tester);
      engine.syncCalls = 0;
      LocalDataChangeNotifier.instance.notifyChanged();
      await tester.pump(const Duration(milliseconds: 500));
      expect(engine.syncCalls, 0);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(engine.syncCalls, 1);

      await tester.pump(FirebaseSyncAutoSync.localChangeDebounce);
      await tester.pump();
      expect(engine.syncCalls, 1);
      await disposeAutoSync(tester);
    });

    testWidgets(
      'token hết hạn: thử lại có backoff giới hạn rồi đồng bộ lại khi có thay đổi',
      (tester) async {
        final engine = await pumpAutoSyncWidget(tester);
        engine.syncCalls = 0;
        engine.constantState = FirebaseSyncState.authError;
        LocalDataChangeNotifier.instance.notifyChanged();
        await tester.pump(FirebaseSyncAutoSync.localChangeDebounce);
        await tester.pump();
        expect(engine.syncCalls, 1);

        await tester.pump(const Duration(seconds: 15));
        await tester.pump();
        expect(engine.syncCalls, 2);
        await tester.pump(const Duration(seconds: 30));
        await tester.pump();
        expect(engine.syncCalls, 3);
        await tester.pump(const Duration(seconds: 60));
        await tester.pump();
        expect(engine.syncCalls, 4);
        await tester.pump(const Duration(seconds: 120));
        await tester.pump();
        expect(engine.syncCalls, 5);
        await tester.pump(const Duration(seconds: 300));
        await tester.pump();
        expect(engine.syncCalls, 6);
        await tester.pump(const Duration(seconds: 600));
        await tester.pump();
        expect(engine.syncCalls, 6);

        engine.constantState = null;
        LocalDataChangeNotifier.instance.notifyChanged();
        await tester.pump(FirebaseSyncAutoSync.localChangeDebounce);
        await tester.pump();
        expect(engine.syncCalls, 7);
        await tester.pump(const Duration(seconds: 300));
        await tester.pump();
        expect(engine.syncCalls, 7);
        await disposeAutoSync(tester);
      },
    );

    testWidgets(
      'đăng xuất rồi đăng nhập lại: không báo lỗi, local vẫn dùng và đồng bộ lại',
      (tester) async {
        final engine = await pumpAutoSyncWidget(tester, uid: null);
        expect(engine.syncCalls, 0);
        expect(
          find.byKey(const ValueKey<String>('auto-sync-child')),
          findsOneWidget,
        );
        LocalDataChangeNotifier.instance.notifyChanged();
        await tester.pump(FirebaseSyncAutoSync.localChangeDebounce);
        await tester.pump();
        expect(engine.syncCalls, 0);
        expect(tester.takeException(), isNull);

        engine.uid = _uid;
        LocalDataChangeNotifier.instance.notifyChanged();
        await tester.pump(FirebaseSyncAutoSync.localChangeDebounce);
        await tester.pump();
        expect(engine.syncCalls, 1);

        engine.uid = null;
        LocalDataChangeNotifier.instance.notifyChanged();
        await tester.pump(FirebaseSyncAutoSync.localChangeDebounce);
        await tester.pump();
        expect(engine.syncCalls, 1);

        engine.uid = _uid;
        LocalDataChangeNotifier.instance.notifyChanged();
        await tester.pump(FirebaseSyncAutoSync.localChangeDebounce);
        await tester.pump();
        expect(engine.syncCalls, 2);
        expect(tester.takeException(), isNull);
        await disposeAutoSync(tester);
      },
    );

    testWidgets('chưa cấu hình Firebase: không lỗi và không đồng bộ', (
      tester,
    ) async {
      final engine = await pumpAutoSyncWidget(tester, configured: false);
      expect(engine.syncCalls, 0);
      LocalDataChangeNotifier.instance.notifyChanged();
      await tester.pump(FirebaseSyncAutoSync.localChangeDebounce);
      await tester.pump();
      expect(engine.syncCalls, 0);
      expect(
        find.byKey(const ValueKey<String>('auto-sync-child')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await disposeAutoSync(tester);
    });

    testWidgets(
      'không chạy đồng bộ trùng khi đang đồng bộ: thay đổi giữa chừng hẹn lượt sau',
      (tester) async {
        final engine = await pumpAutoSyncWidget(tester);
        engine.syncCalls = 0;
        engine.maxActiveSyncs = 0;
        final gate = Completer<void>();
        engine.gate = gate;
        LocalDataChangeNotifier.instance.notifyChanged();
        await tester.pump(FirebaseSyncAutoSync.localChangeDebounce);
        await tester.pump();
        expect(engine.syncCalls, 1);
        expect(engine.activeSyncs, 1);

        LocalDataChangeNotifier.instance.notifyChanged();
        await tester.pump(FirebaseSyncAutoSync.localChangeDebounce);
        await tester.pump();
        expect(engine.syncCalls, 1);
        expect(engine.maxActiveSyncs, 1);

        gate.complete();
        await tester.pump();
        await tester.pump();
        expect(engine.syncCalls, 2);
        expect(engine.maxActiveSyncs, 1);
        await disposeAutoSync(tester);
      },
    );
  });
}
