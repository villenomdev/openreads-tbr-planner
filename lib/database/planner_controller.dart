import 'package:openreads/database/database_provider.dart';
import 'package:openreads/model/planner_item.dart';
import 'package:sqflite/sqflite.dart';

class PlannerController {
  final dbClient = DatabaseProvider.dbProvider;

  static const String tableName = 'plannerTable';

  Future<void> _ensureTableExists(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableName (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_id INTEGER,
        title TEXT NOT NULL,
        author TEXT,
        status TEXT NOT NULL,
        priority INTEGER NOT NULL DEFAULT 0,
        note TEXT,
        planned_start_date TEXT,
        planned_end_date TEXT,
        daily_pages INTEGER,
        total_pages INTEGER,
        tags TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_planner_status ON $tableName(status)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_planner_start ON $tableName(planned_start_date)');
  }

  Future<Database> _getDb() async {
    final db = await dbClient.db;
    await _ensureTableExists(db);
    return db;
  }

  Future<int> createPlannerItem(PlannerItem item) async {
    final db = await _getDb();
    return await db.insert(tableName, item.toMap());
  }

  Future<int> upsertPlannerItem(PlannerItem item) async {
    final db = await _getDb();
    final existing = await db.query(
      tableName,
      where: 'LOWER(title) = ?',
      whereArgs: [item.title.trim().toLowerCase()],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final existingId = existing.first['id'] as int;
      await db.update(
        tableName,
        item.toMap(),
        where: 'id = ?',
        whereArgs: [existingId],
      );
      return existingId;
    } else {
      return await db.insert(tableName, item.toMap());
    }
  }

  Future<int> updatePlannerItem(PlannerItem item) async {
    final db = await _getDb();
    return await db.update(
      tableName,
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<int> deletePlannerItem(int id) async {
    final db = await _getDb();
    return await db.delete(
      tableName,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<PlannerItem>> getPlannedItems() async {
    final db = await _getDb();
    final result = await db.query(
      tableName,
      where: "status = 'planned'",
      orderBy: "planned_start_date ASC, priority DESC",
    );
    return result.map((map) => PlannerItem.fromMap(map)).toList();
  }

  Future<List<PlannerItem>> getWishlistItems() async {
    final db = await _getDb();
    final result = await db.query(
      tableName,
      where: "status = 'wishlist'",
      orderBy: "priority DESC, title ASC",
    );
    return result.map((map) => PlannerItem.fromMap(map)).toList();
  }

  Future<List<PlannerItem>> getFinishedItems() async {
    final db = await _getDb();
    final result = await db.query(
      tableName,
      where: "status = 'finished'",
      orderBy: "updated_at DESC",
    );
    return result.map((map) => PlannerItem.fromMap(map)).toList();
  }

  Future<void> moveToFinished(int id) async {
    final db = await _getDb();
    await db.update(
      tableName,
      {
        'status': 'finished',
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<PlannerItem>> getArchiveItems() async {
    final db = await _getDb();
    final result = await db.query(
      tableName,
      where: "status IN ('finished', 'abandoned')",
      orderBy: "updated_at DESC",
    );
    return result.map((map) => PlannerItem.fromMap(map)).toList();
  }

  Future<List<PlannerItem>> getItemsForMonth(DateTime month) async {
    final db = await _getDb();
    final firstDay = DateTime(month.year, month.month, 1);
    final lastDay = DateTime(month.year, month.month + 1, 0, 23, 59, 59);

    final firstDayStr = firstDay.toIso8601String();
    final lastDayStr = lastDay.toIso8601String();

    final result = await db.rawQuery('''
      SELECT * FROM $tableName
      WHERE status = 'planned'
        AND planned_start_date <= ?
        AND planned_end_date >= ?
      ORDER BY priority DESC
    ''', [lastDayStr, firstDayStr]);

    return result.map((map) => PlannerItem.fromMap(map)).toList();
  }

  Future<void> moveToWishlist(int id) async {
    final db = await _getDb();
    await db.update(
      tableName,
      {
        'status': 'wishlist',
        'planned_start_date': null,
        'planned_end_date': null,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> setStatus(int id, String status) async {
    final db = await _getDb();
    await db.update(
      tableName,
      {
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
