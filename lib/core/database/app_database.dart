import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Lớp quản lý SQLite trên thiết bị.
///
/// Dữ liệu cá nhân (sự kiện, ghi chú, thư viện yêu thích, cài đặt) được lưu
/// riêng khỏi dữ liệu tĩnh đi kèm ứng dụng (assets/data/prayers.json).
class AppDatabase {
  AppDatabase({this.databasePath, this.databaseFactoryOverride});

  static const int schemaVersion = 5;
  static const String databaseName = 'lich_viet_premium.db';

  static final AppDatabase instance = AppDatabase();

  final String? databasePath;
  final DatabaseFactory? databaseFactoryOverride;
  Future<Database>? _databaseFuture;
  Future<void>? _closing;

  Future<Database> get database async {
    // Chỉ chờ khi thực sự có thao tác đóng đang chạy. Tránh yield vô ích
    // trước khi lưu Future mở DB, nếu không close() có thể chạy lọt vào khe này.
    final closing = _closing;
    if (closing != null) await closing;

    final existing = _databaseFuture;
    if (existing != null) return existing;

    final opening = _openDatabase();
    _databaseFuture = opening;
    try {
      return await opening;
    } catch (_) {
      if (identical(_databaseFuture, opening)) {
        _databaseFuture = null;
      }
      rethrow;
    }
  }

  Future<Database> _openDatabase() async {
    final path = databasePath ?? p.join(await getDatabasesPath(), databaseName);
    final factory = databaseFactoryOverride ?? databaseFactory;
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await createSchema(db, version);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          for (var version = oldVersion + 1; version <= newVersion; version++) {
            await migrateTo(db, version);
          }
        },
      ),
    );
  }

  Future<void> close() async {
    // Mọi lệnh close đồng thời phải chờ cùng một thao tác đóng.
    final activeClosing = _closing;
    if (activeClosing != null) {
      await activeClosing;
      return;
    }

    final opening = _databaseFuture;
    if (opening == null) return;

    // Ngăn request mới dùng kết nối trong lúc close đang chạy.
    _databaseFuture = null;
    final closing = opening.then((db) => db.close());
    _closing = closing;
    try {
      await closing;
    } finally {
      if (identical(_closing, closing)) {
        _closing = null;
      }
    }
  }

  static Future<void> createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE schema_migrations (
        version INTEGER PRIMARY KEY,
        applied_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE calendar_metadata (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE calendar_events (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        kind TEXT NOT NULL,
        calendar_type TEXT NOT NULL,
        solar_date TEXT,
        lunar_day INTEGER,
        lunar_month INTEGER,
        lunar_year INTEGER,
        lunar_leap INTEGER NOT NULL DEFAULT 0,
        repeat_yearly INTEGER NOT NULL DEFAULT 0,
        leap_policy TEXT NOT NULL DEFAULT 'regular',
        category TEXT NOT NULL DEFAULT 'other',
        reminder_minutes_before INTEGER NOT NULL DEFAULT 0,
        time_minutes INTEGER NOT NULL DEFAULT 480,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE personal_events (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        kind TEXT NOT NULL,
        calendar_type TEXT NOT NULL,
        solar_date TEXT,
        lunar_day INTEGER,
        lunar_month INTEGER,
        lunar_year INTEGER,
        lunar_leap INTEGER NOT NULL DEFAULT 0,
        repeat_yearly INTEGER NOT NULL DEFAULT 0,
        leap_policy TEXT NOT NULL DEFAULT 'regular',
        category TEXT NOT NULL DEFAULT 'other',
        reminder_minutes_before INTEGER NOT NULL DEFAULT 0,
        time_minutes INTEGER NOT NULL DEFAULT 480,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE reminders (
        id TEXT PRIMARY KEY,
        event_id TEXT NOT NULL,
        event_source TEXT NOT NULL,
        minutes_before INTEGER NOT NULL DEFAULT 0,
        scheduled_at INTEGER,
        notification_id INTEGER,
        is_enabled INTEGER NOT NULL DEFAULT 1,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE notes (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        content TEXT NOT NULL DEFAULT '',
        event_id TEXT,
        pinned INTEGER NOT NULL DEFAULT 0,
        label TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE prayer_articles (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        source TEXT,
        license TEXT,
        version INTEGER NOT NULL DEFAULT 1,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE prayer_favorites (
        article_id TEXT PRIMARY KEY,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE prayer_history (
        article_id TEXT PRIMARY KEY,
        last_read_at INTEGER NOT NULL,
        read_count INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE weather_cache (
        location_key TEXT PRIMARY KEY,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        payload TEXT NOT NULL,
        fetched_at INTEGER NOT NULL,
        expires_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_devices (
        device_id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        public_key TEXT,
        created_at INTEGER NOT NULL,
        last_seen_at INTEGER,
        revoked_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_metadata (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE conflict_records (
        id TEXT PRIMARY KEY,
        vault_id TEXT NOT NULL DEFAULT '',
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        local_json TEXT,
        remote_json TEXT,
        resolution TEXT,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_calendar_events_updated ON calendar_events(updated_at)',
    );
    await db.execute(
      'CREATE INDEX idx_calendar_events_deleted ON calendar_events(deleted_at)',
    );
    await db.execute(
      'CREATE INDEX idx_personal_events_updated ON personal_events(updated_at)',
    );
    await db.execute(
      'CREATE INDEX idx_personal_events_deleted ON personal_events(deleted_at)',
    );
    await db.execute('CREATE INDEX idx_reminders_event ON reminders(event_id)');
    await db.execute('CREATE INDEX idx_notes_event ON notes(event_id)');
    await db.execute('CREATE INDEX idx_notes_deleted ON notes(deleted_at)');
    await db.execute(
      'CREATE INDEX idx_conflict_records_vault '
      'ON conflict_records(vault_id, entity_type, created_at)',
    );

    await createFirebaseSyncTables(db);
    await createPersonalPrayerTables(db);

    await db.insert(
        'schema_migrations',
        <String, Object?>{
          'version': version,
          'applied_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Bảng trạng thái đồng bộ Firestore (schema v2).
  ///
  /// `firebase_sync_records` lưu bản chụp gốc (base) của lần đồng bộ gần nhất
  /// cho từng bản ghi để hợp nhất ba chiều; `firebase_sync_history` lưu các
  /// phiên bản cũ để người dùng khôi phục.
  static Future<void> createFirebaseSyncTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS firebase_sync_records (
        vault_id TEXT NOT NULL DEFAULT '',
        record_id TEXT NOT NULL,
        record_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        revision INTEGER NOT NULL,
        device_id TEXT NOT NULL,
        schema_version INTEGER NOT NULL,
        crypto_version TEXT NOT NULL,
        deleted_at INTEGER,
        updated_at INTEGER NOT NULL,
        base_json TEXT NOT NULL,
        PRIMARY KEY (vault_id, record_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS firebase_sync_history (
        id TEXT PRIMARY KEY,
        vault_id TEXT NOT NULL DEFAULT '',
        record_id TEXT NOT NULL,
        record_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        revision INTEGER NOT NULL,
        device_id TEXT NOT NULL,
        source TEXT NOT NULL,
        fields_json TEXT NOT NULL,
        saved_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_firebase_sync_history_record '
      'ON firebase_sync_history(record_id, saved_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_firebase_sync_history_vault '
      'ON firebase_sync_history(vault_id, record_id, saved_at)',
    );
  }

  /// Nâng cấp bảng đồng bộ Firebase để mỗi vault có bản ghi local riêng
  /// (schema v4). Giữ nguyên dữ liệu cũ với `vault_id = ''` và để engine gán
  /// vào vault hiện tại ở lần đồng bộ đầu tiên.
  static Future<void> upgradeFirebaseSyncTablesForVaults(Database db) async {
    final recordColumns = await db.rawQuery(
      'PRAGMA table_info(firebase_sync_records)',
    );
    final hasVaultColumn = recordColumns.any(
      (row) => row['name'] == 'vault_id',
    );
    if (!hasVaultColumn) {
      await db.execute(
        'ALTER TABLE firebase_sync_records RENAME TO firebase_sync_records_old',
      );
      await db.execute('''
        CREATE TABLE firebase_sync_records (
          vault_id TEXT NOT NULL DEFAULT '',
          record_id TEXT NOT NULL,
          record_type TEXT NOT NULL,
          entity_id TEXT NOT NULL,
          revision INTEGER NOT NULL,
          device_id TEXT NOT NULL,
          schema_version INTEGER NOT NULL,
          crypto_version TEXT NOT NULL,
          deleted_at INTEGER,
          updated_at INTEGER NOT NULL,
          base_json TEXT NOT NULL,
          PRIMARY KEY (vault_id, record_id)
        )
      ''');
      await db.execute('''
        INSERT INTO firebase_sync_records (
          vault_id, record_id, record_type, entity_id, revision, device_id,
          schema_version, crypto_version, deleted_at, updated_at, base_json
        )
        SELECT
          '', record_id, record_type, entity_id, revision, device_id,
          schema_version, crypto_version, deleted_at, updated_at, base_json
        FROM firebase_sync_records_old
      ''');
      await db.execute('DROP TABLE firebase_sync_records_old');
    }

    final historyColumns = await db.rawQuery(
      'PRAGMA table_info(firebase_sync_history)',
    );
    if (!historyColumns.any((row) => row['name'] == 'vault_id')) {
      await db.execute(
        "ALTER TABLE firebase_sync_history "
        "ADD COLUMN vault_id TEXT NOT NULL DEFAULT ''",
      );
    }
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_firebase_sync_history_vault '
      'ON firebase_sync_history(vault_id, record_id, saved_at)',
    );

    final conflictColumns = await db.rawQuery(
      'PRAGMA table_info(conflict_records)',
    );
    if (!conflictColumns.any((row) => row['name'] == 'vault_id')) {
      await db.execute(
        "ALTER TABLE conflict_records "
        "ADD COLUMN vault_id TEXT NOT NULL DEFAULT ''",
      );
    }
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_conflict_records_vault '
      'ON conflict_records(vault_id, entity_type, created_at)',
    );
  }

  /// Thêm trường ghim/nhãn màu cho ghi chú (schema v5), giữ dữ liệu cũ.
  static Future<void> upgradeNotesForPinAndLabel(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(notes)');
    final names = columns.map((row) => row['name']).toSet();
    if (!names.contains('pinned')) {
      await db.execute(
        'ALTER TABLE notes ADD COLUMN pinned INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!names.contains('label')) {
      await db.execute('ALTER TABLE notes ADD COLUMN label TEXT');
    }
  }

  /// Bảng bài văn khấn riêng của người dùng (schema v3).
  ///
  /// Bản riêng được lưu trên thiết bị, không ghi đè dữ liệu tĩnh; xóa là xóa
  /// mềm để còn khôi phục và giữ lịch sử.
  static Future<void> createPersonalPrayerTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS prayer_personal_articles (
        id TEXT PRIMARY KEY,
        based_on_id TEXT,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        occasion TEXT NOT NULL DEFAULT '',
        tradition TEXT NOT NULL DEFAULT '',
        intro TEXT NOT NULL DEFAULT '',
        offering_guide TEXT NOT NULL DEFAULT '',
        prayer_text TEXT NOT NULL,
        explanation TEXT NOT NULL DEFAULT '',
        source_refs_json TEXT NOT NULL DEFAULT '[]',
        editorial_status TEXT NOT NULL,
        license_status TEXT NOT NULL,
        version TEXT NOT NULL DEFAULT '1.0',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_prayer_personal_updated '
      'ON prayer_personal_articles(updated_at)',
    );
  }

  static Future<void> migrateTo(Database db, int version) async {
    switch (version) {
      case 1:
        await createSchema(db, 1);
        break;
      case 2:
        await createFirebaseSyncTables(db);
        await db.insert(
            'schema_migrations',
            <String, Object?>{
              'version': 2,
              'applied_at': DateTime.now().millisecondsSinceEpoch,
            },
            conflictAlgorithm: ConflictAlgorithm.replace);
        break;
      case 3:
        await createPersonalPrayerTables(db);
        await db.insert(
            'schema_migrations',
            <String, Object?>{
              'version': 3,
              'applied_at': DateTime.now().millisecondsSinceEpoch,
            },
            conflictAlgorithm: ConflictAlgorithm.replace);
        break;
      case 4:
        await upgradeFirebaseSyncTablesForVaults(db);
        await db.insert(
            'schema_migrations',
            <String, Object?>{
              'version': 4,
              'applied_at': DateTime.now().millisecondsSinceEpoch,
            },
            conflictAlgorithm: ConflictAlgorithm.replace);
        break;
      case 5:
        await upgradeNotesForPinAndLabel(db);
        await db.insert(
            'schema_migrations',
            <String, Object?>{
              'version': 5,
              'applied_at': DateTime.now().millisecondsSinceEpoch,
            },
            conflictAlgorithm: ConflictAlgorithm.replace);
        break;
      default:
        // Các migration tương lai được thêm vào đây, mỗi phiên bản một nhánh.
        // Không xóa dữ liệu người dùng khi nâng cấp.
        break;
    }
  }
}
