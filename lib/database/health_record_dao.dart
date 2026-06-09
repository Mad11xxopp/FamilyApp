import 'package:sqflite/sqflite.dart';

import '../models/health_record.dart';
import '../services/local_crypto_service.dart';
import 'db_helper.dart';

/// Data-access object for the `health_records` table.
///
/// Provides typed CRUD operations that map directly to [HealthRecord].
/// All data is persisted in the local SQLite database (offline-first,
/// privacy-by-design).  Each record has a [HealthRecordType] so the UI
/// can bucket entries into categories: allergies, medications, illnesses,
/// vaccinations, and doctor notes.
class HealthRecordDao {
  final DBHelper _db;
  final LocalCryptoService _crypto;

  HealthRecordDao(this._db, {LocalCryptoService? crypto})
    : _crypto = crypto ?? LocalCryptoService.instance;

  // ─── Table definition ──────────────────────────────────────────────────────

  /// Table name used in the SQLite database.
  static const table = 'health_records';

  /// SQL statement that creates the health_records table.
  ///
  /// Called from [DBHelper._onCreate] during first-time database setup.
  /// The `type` column stores the [HealthRecordType] enum name as TEXT
  /// (e.g. "allergy", "medication") to keep things human-readable.
  static const createTableSQL = '''
    CREATE TABLE $table (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      child_id    INTEGER NOT NULL,
      type        TEXT    NOT NULL,
      title       TEXT    NOT NULL,
      description TEXT    NOT NULL DEFAULT '',
      date        TEXT,
      sync_status TEXT    NOT NULL DEFAULT 'pending',
      remote_id   TEXT,
      created_at  TEXT    NOT NULL,
      updated_at  TEXT    NOT NULL,
      FOREIGN KEY (child_id) REFERENCES children(id) ON DELETE CASCADE
    )
  ''';

  // ─── Fetch ─────────────────────────────────────────────────────────────────

  /// All health records across every child, newest first.
  Future<List<HealthRecord>> fetchAll() async {
    final rows = await _db.queryAll(table, orderBy: 'updated_at DESC');
    return _recordsFromRows(rows);
  }

  /// A single record by primary key, or `null` if not found.
  Future<HealthRecord?> fetchById(int id) async {
    final rows = await _db.queryAll(
      table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _recordFromRow(rows.first);
  }

  /// A single record by the backend id stored in [HealthRecord.remoteId].
  Future<HealthRecord?> fetchByRemoteId(String remoteId) async {
    final rows = await _db.queryAll(
      table,
      where: 'remote_id = ?',
      whereArgs: [remoteId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _recordFromRow(rows.first);
  }

  /// Every record for a given child, newest first.
  Future<List<HealthRecord>> fetchByChild(int childId) async {
    final rows = await _db.queryAll(
      table,
      where: 'child_id = ?',
      whereArgs: [childId],
      orderBy: 'updated_at DESC',
    );
    return _recordsFromRows(rows);
  }

  /// Records for a child filtered by [type] (e.g. only allergies).
  Future<List<HealthRecord>> fetchByChildAndType(
    int childId,
    HealthRecordType type,
  ) async {
    final rows = await _db.queryAll(
      table,
      where: 'child_id = ? AND type = ?',
      whereArgs: [childId, type.name],
      orderBy: 'updated_at DESC',
    );
    return _recordsFromRows(rows);
  }

  /// Counts grouped by [HealthRecordType] for a single child.
  ///
  /// Useful for dashboard summaries without loading every row.
  Future<Map<HealthRecordType, int>> countsByType(int childId) async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      'SELECT type, COUNT(*) AS cnt FROM $table WHERE child_id = ? GROUP BY type',
      [childId],
    );
    final counts = <HealthRecordType, int>{};
    for (final row in rows) {
      final typeName = row['type'] as String;
      final match = HealthRecordType.values.where((e) => e.name == typeName);
      if (match.isNotEmpty) {
        counts[match.first] = row['cnt'] as int;
      }
    }
    return counts;
  }

  /// Records updated after [since] — for a future sync service.
  Future<List<HealthRecord>> fetchUpdatedSince(DateTime since) async {
    final rows = await _db.queryUpdatedSince(table, since);
    return _recordsFromRows(rows);
  }

  // ─── Sync helpers ──────────────────────────────────────────────────────────

  /// Records that need to be pushed to the remote backend.
  Future<List<HealthRecord>> fetchPending() async {
    final rows = await _db.queryAll(
      table,
      where: "sync_status = 'pending' OR sync_status = 'failed'",
      orderBy: 'updated_at ASC',
    );
    return _recordsFromRows(rows);
  }

  /// Number of records waiting to be synced.
  Future<int> pendingCount() async {
    final db = await _db.database;
    final result = await db.rawQuery(
      "SELECT COUNT(*) AS cnt FROM $table WHERE sync_status IN ('pending', 'failed')",
    );
    return (result.first['cnt'] as int?) ?? 0;
  }

  /// Mark a record as successfully synced and store the server-assigned id.
  Future<void> markSynced(int localId, {String? remoteId}) async {
    final db = await _db.database;
    await db.update(
      table,
      {
        'sync_status': SyncStatus.synced.name,
        if (remoteId != null) 'remote_id': remoteId,
      },
      where: 'id = ?',
      whereArgs: [localId],
    );
  }

  /// Mark a record's sync attempt as failed so it can be retried later.
  Future<void> markFailed(int localId) async {
    final db = await _db.database;
    await db.update(
      table,
      {'sync_status': SyncStatus.failed.name},
      where: 'id = ?',
      whereArgs: [localId],
    );
  }

  /// Bulk-mark a list of local ids as synced.
  Future<void> markAllSynced(List<int> localIds) async {
    if (localIds.isEmpty) return;
    final db = await _db.database;
    final placeholders = List.filled(localIds.length, '?').join(', ');
    await db.rawUpdate(
      "UPDATE $table SET sync_status = '${SyncStatus.synced.name}' "
      'WHERE id IN ($placeholders)',
      localIds,
    );
  }

  // ─── Insert ────────────────────────────────────────────────────────────────

  /// Insert a new health record and return the auto-generated row id.
  Future<int> insert(HealthRecord record) async =>
      _db.insert(table, await _toStorageMap(record));

  /// Insert multiple records in a single transaction (e.g. seed data).
  Future<void> insertAll(List<HealthRecord> records) async {
    final db = await _db.database;
    final rows = await Future.wait(records.map(_toStorageMap));
    await db.transaction((txn) async {
      for (final row in rows) {
        await txn.insert(
          table,
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  // ─── Update ────────────────────────────────────────────────────────────────

  /// Update an existing record. The record must have a non-null [id].
  Future<void> update(HealthRecord record) {
    assert(record.id != null, 'Cannot update a record without an id');
    return _toStorageMap(
      record,
    ).then((row) => _db.update(table, row, id: record.id!)).then((_) {});
  }

  // ─── Delete ────────────────────────────────────────────────────────────────

  /// Delete a single record by its primary key.
  Future<void> delete(int id) => _db.delete(table, id: id).then((_) {});

  /// Delete every health record for a given child.
  Future<void> deleteByChild(int childId) async {
    final db = await _db.database;
    await db.delete(table, where: 'child_id = ?', whereArgs: [childId]);
  }

  /// Delete every record in the table (useful for testing or full reset).
  Future<void> deleteAll() async {
    final db = await _db.database;
    await db.delete(table);
  }

  Future<Map<String, dynamic>> _toStorageMap(HealthRecord record) async {
    final map = record.toMap();
    map['title'] = await _crypto.encryptText(record.title);
    map['description'] = await _crypto.encryptText(record.description);
    return map;
  }

  Future<HealthRecord> _recordFromRow(Map<String, dynamic> row) async {
    final decrypted = Map<String, dynamic>.from(row);
    decrypted['title'] = await _crypto.decryptText(
      (row['title'] as String?) ?? '',
    );
    decrypted['description'] = await _crypto.decryptText(
      (row['description'] as String?) ?? '',
    );
    return HealthRecord.fromMap(decrypted);
  }

  Future<List<HealthRecord>> _recordsFromRows(
    List<Map<String, dynamic>> rows,
  ) => Future.wait(rows.map(_recordFromRow));
}
