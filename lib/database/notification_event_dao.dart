import '../models/notification_event.dart';
import 'db_helper.dart';

class NotificationEventDao {
  final DBHelper _db;

  NotificationEventDao(this._db);

  static const table = 'notification_events';

  Future<int> insert(NotificationEvent event) =>
      _db.insert(table, event.toMap());

  Future<NotificationEvent?> fetchBySource({
    required String sourceModule,
    required int sourceId,
    int? familyId,
  }) async {
    final rows = await _db.queryAll(
      table,
      where:
          familyId == null
              ? 'source_module = ? AND source_id = ?'
              : 'source_module = ? AND source_id = ? AND (family_id = ? OR family_id IS NULL)',
      whereArgs:
          familyId == null
              ? [sourceModule, sourceId]
              : [sourceModule, sourceId, familyId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return NotificationEvent.fromMap(rows.first);
  }

  Future<List<NotificationEvent>> fetchRecent({
    int? familyId,
    int limit = 50,
  }) async {
    final rows = await _db.queryAll(
      table,
      where:
          familyId == null
              ? 'dismissed_at IS NULL'
              : '(family_id = ? OR family_id IS NULL) AND dismissed_at IS NULL',
      whereArgs: familyId == null ? null : [familyId],
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(NotificationEvent.fromMap).toList();
  }

  Future<int> unreadCount({int? familyId}) async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      familyId == null
          ? 'SELECT COUNT(*) AS cnt FROM $table WHERE read_at IS NULL AND dismissed_at IS NULL'
          : 'SELECT COUNT(*) AS cnt FROM $table WHERE (family_id = ? OR family_id IS NULL) AND read_at IS NULL AND dismissed_at IS NULL',
      familyId == null ? <Object?>[] : [familyId],
    );
    return (rows.first['cnt'] as int?) ?? 0;
  }

  Future<void> markRead(int id) async {
    final db = await _db.database;
    await db.update(
      table,
      {'read_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> markAllRead({int? familyId}) async {
    final db = await _db.database;
    await db.update(
      table,
      {'read_at': DateTime.now().toIso8601String()},
      where:
          familyId == null
              ? 'dismissed_at IS NULL'
              : '(family_id = ? OR family_id IS NULL) AND dismissed_at IS NULL',
      whereArgs: familyId == null ? null : [familyId],
    );
  }

  Future<void> dismiss(int id) async {
    final db = await _db.database;
    await db.update(
      table,
      {'dismissed_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
