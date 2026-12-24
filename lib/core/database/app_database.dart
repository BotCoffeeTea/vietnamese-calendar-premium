import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'app_database_schema.dart';

/// Lớp quản lý SQLite trên thiết bị.
///
/// Dữ liệu cá nhân (sự kiện, ghi chú, thư viện yêu thích, cài đặt) được lưu
/// riêng khỏi dữ liệu tĩnh đi kèm ứng dụng (assets/data/prayers.json).
/// Schema và migration nằm ở `AppDatabaseSchema`.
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

  static Future<void> createSchema(Database db, int version) =>
      AppDatabaseSchema.createSchema(db, version);

  /// Bảng trạng thái đồng bộ Firestore (schema v2).
  static Future<void> createFirebaseSyncTables(Database db) =>
      AppDatabaseSchema.createFirebaseSyncTables(db);

  /// Nâng cấp bảng đồng bộ Firebase để mỗi vault có bản ghi local riêng
  /// (schema v4).
  static Future<void> upgradeFirebaseSyncTablesForVaults(Database db) =>
      AppDatabaseSchema.upgradeFirebaseSyncTablesForVaults(db);

  /// Thêm trường ghim/nhãn màu cho ghi chú (schema v5), giữ dữ liệu cũ.
  static Future<void> upgradeNotesForPinAndLabel(Database db) =>
      AppDatabaseSchema.upgradeNotesForPinAndLabel(db);

  /// Bảng bài văn khấn riêng của người dùng (schema v3).
  static Future<void> createPersonalPrayerTables(Database db) =>
      AppDatabaseSchema.createPersonalPrayerTables(db);

  static Future<void> migrateTo(Database db, int version) =>
      AppDatabaseSchema.migrateTo(db, version);
}
