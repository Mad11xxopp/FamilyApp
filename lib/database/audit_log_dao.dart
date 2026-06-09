import '../models/audit_log_entry.dart';
import 'db_helper.dart';

class AuditLogDao {
  final DBHelper _db;

  AuditLogDao(this._db);

  static const table = 'audit_log';

  Future<int> insert(AuditLogEntry entry) => _db.insert(table, entry.toMap());

  Future<List<AuditLogEntry>> fetchRecent({
    int? familyId,
    int limit = 100,
  }) async {
    final rows = await _db.queryAll(
      table,
      where: familyId == null ? null : 'family_id = ? OR family_id IS NULL',
      whereArgs: familyId == null ? null : [familyId],
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(AuditLogEntry.fromMap).toList();
  }
}
