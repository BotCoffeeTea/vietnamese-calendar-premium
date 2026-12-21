import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/events/data/event_repository.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/notes/data/notes_repository.dart';
import 'package:vietnamese_calendar_premium/features/settings/data/backup_service.dart';
import 'package:vietnamese_calendar_premium/features/sync/data/sync_service.dart';

http.Response _json(Object body, {int status = 200}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: <String, String>{
      'content-type': 'application/json; charset=utf-8',
    },
  );
}

class _FakeSyncServer {
  final Map<String, Map<String, Object?>> devices =
      <String, Map<String, Object?>>{};
  final Map<String, String> tokens = <String, String>{};
  final Map<String, Map<String, Object?>> vaults =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, Object?>> links =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, Object?>> recoveries =
      <String, Map<String, Object?>>{};
  int counter = 0;

  late final MockClient client = MockClient(handle);

  String? _deviceOf(http.Request request) {
    final auth = request.headers['authorization'] ?? '';
    if (!auth.startsWith('Bearer ')) return null;
    return tokens[auth.substring('Bearer '.length)];
  }

  Map<String, Object?> _body(http.Request request) {
    if (request.body.trim().isEmpty) return <String, Object?>{};
    final decoded = jsonDecode(request.body);
    if (decoded is! Map<Object?, Object?>) {
      return <String, Object?>{};
    }
    return decoded.map(
      (key, value) => MapEntry(key.toString(), value),
    );
  }

  http.Response _fail(String code, String message, int status) {
    return _json(
      <String, Object?>{
        'ok': false,
        'apiVersion': 1,
        'error': <String, Object?>{'code': code, 'message': message},
      },
      status: status,
    );
  }

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    final body = _body(request);
    final deviceId = _deviceOf(request);

    if (request.method == 'POST' && path == '/sync/register') {
      final id = body['deviceId']! as String;
      final token = 'token${++counter}';
      tokens[token] = id;
      devices[id] = <String, Object?>{
        ...body,
        'token': token,
      };
      return _json(<String, Object?>{
        'ok': true,
        'apiVersion': 1,
        'token': token,
        'deviceId': id,
      });
    }

    if (deviceId == null) {
      return _fail('unauthorized', 'Thiếu token', 401);
    }

    if (request.method == 'POST' && path == '/sync/device/link') {
      final action = body['action'];
      if (action == 'create') {
        final linkId = 'link-${++counter}';
        final expiresAt =
            DateTime.now().add(const Duration(minutes: 5)).millisecondsSinceEpoch;
        links[linkId] = <String, Object?>{
          'linkId': linkId,
          'code': '123456',
          'ownerDeviceId': deviceId,
          'ownerExchangePublicKey': body['exchangePublicKey'],
          'ownerIdentityPublicKey': body['identityPublicKey'],
          'vaultId': body['vaultId'],
          'status': 'waiting',
          'expiresAt': expiresAt,
        };
        return _json(<String, Object?>{
          'ok': true,
          'apiVersion': 1,
          'code': '123456',
          'linkId': linkId,
          'expiresAt': expiresAt,
          'vaultId': body['vaultId'],
        });
      }

      if (action == 'join') {
        Map<String, Object?>? link;
        for (final candidate in links.values) {
          if (candidate['code'] == body['code'] &&
              candidate['status'] == 'waiting') {
            link = candidate;
            break;
          }
        }
        if (link == null) {
          return _fail('link_not_found', 'Mã không hợp lệ', 404);
        }
        link['joinerDeviceId'] = deviceId;
        link['joinerExchangePublicKey'] = body['exchangePublicKey'];
        link['joinerIdentityPublicKey'] = body['identityPublicKey'];
        link['status'] = 'joined';
        return _json(<String, Object?>{
          'ok': true,
          'apiVersion': 1,
          'linkId': link['linkId'],
          'vaultId': link['vaultId'],
          'ownerExchangePublicKey': link['ownerExchangePublicKey'],
          'ownerIdentityPublicKey': link['ownerIdentityPublicKey'],
          'expiresAt': link['expiresAt'],
        });
      }

      if (action == 'status') {
        final link = links[body['linkId']];
        if (link == null) return _fail('link_not_found', 'Không thấy link', 404);
        if (link['ownerDeviceId'] == deviceId) {
          return _json(<String, Object?>{
            'ok': true,
            'apiVersion': 1,
            'status': link['status'],
            'joinerExchangePublicKey': link['joinerExchangePublicKey'],
            'joinerIdentityPublicKey': link['joinerIdentityPublicKey'],
            'completedAt': link['completedAt'],
          });
        }
        if (link['joinerDeviceId'] == deviceId) {
          return _json(<String, Object?>{
            'ok': true,
            'apiVersion': 1,
            'status': link['status'],
            'ownerExchangePublicKey': link['ownerExchangePublicKey'],
            'ownerIdentityPublicKey': link['ownerIdentityPublicKey'],
            'encryptedVaultKey': link['encryptedVaultKey'],
            'nonce': link['nonce'],
            'mac': link['mac'],
            'signature': link['signature'],
            'completedAt': link['completedAt'],
          });
        }
        return _fail('forbidden', 'Không thuộc link', 403);
      }

      if (action == 'complete') {
        final link = links[body['linkId']];
        if (link == null) return _fail('link_not_found', 'Không thấy link', 404);
        if (link['ownerDeviceId'] != deviceId) {
          return _fail('forbidden', 'Không phải chủ link', 403);
        }
        link['status'] = 'complete';
        link['encryptedVaultKey'] = body['encryptedVaultKey'];
        link['nonce'] = body['nonce'];
        link['mac'] = body['mac'];
        link['signature'] = body['signature'];
        link['completedAt'] = DateTime.now().millisecondsSinceEpoch;
        return _json(<String, Object?>{
          'ok': true,
          'apiVersion': 1,
          'linkId': link['linkId'],
        });
      }
    }

    if (request.method == 'POST' && path == '/sync/push') {
      final vaultId = body['vaultId']! as String;
      final baseVersion = body['baseVersion']! as int;
      final existing = vaults[vaultId];
      if (existing == null) {
        if (baseVersion != 0) {
          return _json(
            <String, Object?>{
              'ok': false,
              'apiVersion': 1,
              'error': <String, Object?>{
                'code': 'conflict',
                'message': 'Vault chưa tồn tại',
                'currentVersion': 0,
              },
            },
            status: 409,
          );
        }
        vaults[vaultId] = <String, Object?>{
          ...body,
          'version': 1,
        };
        return _json(<String, Object?>{
          'ok': true,
          'apiVersion': 1,
          'version': 1,
        });
      }
      final current = existing['version']! as int;
      if (baseVersion != current) {
        return _json(
          <String, Object?>{
            'ok': false,
            'apiVersion': 1,
            'error': <String, Object?>{
              'code': 'conflict',
              'message': 'Vault đã thay đổi',
              'currentVersion': current,
            },
          },
          status: 409,
        );
      }
      final next = current + 1;
      vaults[vaultId] = <String, Object?>{
        ...body,
        'version': next,
      };
      return _json(<String, Object?>{
        'ok': true,
        'apiVersion': 1,
        'version': next,
      });
    }

    if (request.method == 'POST' && path == '/sync/pull') {
      final vault = vaults[body['vaultId']];
      if (vault == null) {
        return _json(<String, Object?>{
          'ok': true,
          'apiVersion': 1,
          'exists': false,
        });
      }
      return _json(<String, Object?>{
        'ok': true,
        'apiVersion': 1,
        'exists': true,
        ...vault,
      });
    }

    if (request.method == 'POST' && path == '/sync/recovery') {
      if (body['action'] == 'store') {
        recoveries[body['recoveryId']! as String] = body;
        return _json(<String, Object?>{'ok': true, 'apiVersion': 1});
      }
      if (body['action'] == 'fetch') {
        final recovery = recoveries[body['recoveryId']];
        if (recovery == null) {
          return _fail('recovery_not_found', 'Không thấy khóa', 404);
        }
        return _json(<String, Object?>{
          'ok': true,
          'apiVersion': 1,
          'vaultId': recovery['vaultId'],
          'nonce': recovery['nonce'],
          'ciphertext': recovery['ciphertext'],
          'mac': recovery['mac'],
        });
      }
    }

    if (request.method == 'POST' && path == '/sync/revoke') {
      tokens.removeWhere((_, id) => id == deviceId);
      return _json(<String, Object?>{'ok': true, 'apiVersion': 1});
    }

    return _fail('not_found', 'Không có endpoint', 404);
  }
}

class _Device {
  _Device({
    required this.db,
    required this.events,
    required this.sync,
  });

  final AppDatabase db;
  final EventRepository events;
  final SyncService sync;
}

Future<_Device> createDevice(_FakeSyncServer server) async {
  final db = AppDatabase(
    databasePath: ':memory:',
    databaseFactoryOverride: databaseFactoryFfi,
  );
  final events = EventRepository(db);
  final notes = NotesRepository(db);
  final backup = BackupService(db, events, notes);
  final sync = SyncService(
    db,
    backup,
    storage: InMemoryKeyValueStore(),
    client: server.client,
  );
  await sync.setServerUrl('https://sync.test');
  return _Device(db: db, events: events, sync: sync);
}

AppEvent buildEvent({
  required String id,
  required String title,
  required EventSource source,
}) {
  final now = DateTime(2024, 5, 12);
  return AppEvent(
    id: id,
    title: title,
    kind: source == EventSource.personal
        ? EventKind.birthday
        : EventKind.other,
    calendarType: CalendarType.solar,
    solarDate: SolarDate(year: 2024, month: 6, day: 10),
    repeatYearly: true,
    category: source == EventSource.personal
        ? EventCategory.birthday
        : EventCategory.family,
    createdAt: now,
    updatedAt: now,
    source: source,
  );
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

  test('đăng ký, mã hóa vault, khóa khôi phục và khôi phục thiết bị mới', () async {
    final server = _FakeSyncServer();
    final a = await createDevice(server);
    await a.events.save(
      buildEvent(
        id: 'evt-calendar',
        title: 'Giỗ bà',
        source: EventSource.calendar,
      ),
    );
    await a.events.save(
      buildEvent(
        id: 'evt-personal',
        title: 'Sinh nhật mẹ',
        source: EventSource.personal,
      ),
    );
    await a.sync.push();

    final statusA = await a.sync.status();
    expect(statusA.registered, isTrue);
    expect(statusA.lastVersion, 1);
    expect(statusA.deviceId, isNotNull);
    expect(statusA.vaultId, isNotNull);

    final recoveryCode = await a.sync.createRecoveryKey();
    expect(recoveryCode, hasLength(39));

    final b = await createDevice(server);
    await b.sync.recover(recoveryCode);
    expect(await b.sync.pull(apply: true), isTrue);

    final statusB = await b.sync.status();
    expect(statusB.registered, isTrue);
    expect(statusB.vaultId, statusA.vaultId);
    expect(statusB.lastVersion, 1);

    final eventsB = await b.events.getAll();
    expect(eventsB.length, 2);
    expect(
      eventsB.map((event) => event.title).toSet(),
      <String>{'Giỗ bà', 'Sinh nhật mẹ'},
    );

    await a.db.close();
    await b.db.close();
  });

  test('liên kết thiết bị bằng mã 6 số, E2EE và thu hồi thiết bị', () async {
    final server = _FakeSyncServer();
    final a = await createDevice(server);
    await a.events.save(
      buildEvent(
        id: 'evt-link',
        title: 'Sự kiện liên kết',
        source: EventSource.calendar,
      ),
    );
    await a.sync.push();
    final statusA = await a.sync.status();

    final link = await a.sync.createLinkCode();
    expect(link.code, '123456');
    expect(link.linkId, isNotEmpty);

    final b = await createDevice(server);
    final joinFuture = b.sync.joinLink(link.code);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await a.sync.completeLink(link);
    await joinFuture;

    final statusB = await b.sync.status();
    expect(statusB.vaultId, statusA.vaultId);
    expect(await b.sync.pull(apply: true), isTrue);
    final eventsB = await b.events.getAll();
    expect(eventsB.length, 1);
    expect(eventsB.first.title, 'Sự kiện liên kết');

    await b.sync.revokeThisDevice();
    final revoked = await b.sync.status();
    expect(revoked.registered, isFalse);

    await a.db.close();
    await b.db.close();
  });

  test('xử lý xung đột phiên bản và ghi đè có chủ đích', () async {
    final server = _FakeSyncServer();
    final a = await createDevice(server);
    await a.events.save(
      buildEvent(
        id: 'evt-conflict',
        title: 'Sự kiện xung đột',
        source: EventSource.calendar,
      ),
    );
    await a.sync.push();
    final status = await a.sync.status();
    final vaultId = status.vaultId!;

    server.vaults[vaultId]!['version'] = 2;

    await expectLater(
      a.sync.push(),
      throwsA(isA<SyncConflictException>()),
    );
    final db = await a.db.database;
    final conflicts = await db.query('conflict_records');
    expect(conflicts.length, 1);
    expect(conflicts.first['resolution'], 'pending');

    await a.sync.push(force: true);
    final afterForce = await a.sync.status();
    expect(afterForce.lastVersion, 3);

    await a.db.close();
  });
}
