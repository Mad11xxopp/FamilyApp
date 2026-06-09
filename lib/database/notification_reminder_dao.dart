import '../models/notification_reminder.dart';
import 'db_helper.dart';

class NotificationReminderDao {
  final DBHelper _db;

  NotificationReminderDao(this._db);

  static const table = 'notification_reminders';

  Future<int> insert(NotificationReminder reminder) =>
      _db.insert(table, reminder.toMap());

  Future<List<NotificationReminder>> fetchAll({int? familyId}) async {
    final rows = await _db.queryAll(
      table,
      where: familyId == null ? null : 'family_id = ? OR family_id IS NULL',
      whereArgs: familyId == null ? null : [familyId],
      orderBy: 'is_enabled DESC, scheduled_at ASC',
    );
    return rows.map(NotificationReminder.fromMap).toList();
  }

  Future<List<NotificationReminder>> fetchDue({
    required DateTime until,
    int? familyId,
  }) async {
    final rows = await _db.queryAll(
      table,
      where:
          familyId == null
              ? 'is_enabled = 1'
              : '(family_id = ? OR family_id IS NULL) AND is_enabled = 1',
      whereArgs: familyId == null ? null : [familyId],
      orderBy: 'scheduled_at ASC',
    );

    return rows
        .map(NotificationReminder.fromMap)
        .where((reminder) => reminder.notifyAt.isBefore(until))
        .toList();
  }

  Future<NotificationReminder?> fetchById(int id) async {
    final rows = await _db.queryAll(
      table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return NotificationReminder.fromMap(rows.first);
  }

  Future<NotificationReminder?> fetchBySource({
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
      orderBy: 'updated_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return NotificationReminder.fromMap(rows.first);
  }

  Future<void> update(NotificationReminder reminder) {
    assert(reminder.id != null, 'Cannot update a reminder without an id');
    return _db.update(table, reminder.toMap(), id: reminder.id!).then((_) {});
  }

  Future<void> delete(int id) => _db.delete(table, id: id).then((_) {});
}
