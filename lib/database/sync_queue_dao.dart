import 'dart:convert';
import 'db_helper.dart';

/// Represents a single queued offline change waiting to be synced.
class SyncQueueEntry {
  final int? id;

  /// Which module: 'schedule', 'budget', or 'health'.
  final String module;

  /// The operation: 'create', 'update', or 'delete'.
  final String operation;

  /// The local row id of the record in its own table.
  final int localId;

  /// JSON-encoded snapshot of the record data (for create/update).
  final String? payload;

  final DateTime createdAt;

  SyncQueueEntry({
    this.id,
    required this.module,
    required this.operation,
    required this.localId,
    this.payload,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'module': module,
        'operation': operation,
        'local_id': localId,
        'payload': payload,
        'created_at': createdAt.toIso8601String(),
      };

  factory SyncQueueEntry.fromMap(Map<String, dynamic> m) => SyncQueueEntry(
        id: m['id'] as int?,
        module: m['module'] as String,
        operation: m['operation'] as String,
        localId: m['local_id'] as int,
        payload: m['payload'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
      );

  /// Decode the JSON payload back into a map.
  Map<String, dynamic>? get payloadMap =>
      payload != null ? jsonDecode(payload!) as Map<String, dynamic> : null;
}

/// Data-access object for the `sync_queue` table.
///
/// The sync queue tracks every offline mutation (create / update / delete)
/// across all modules so [SyncService] can replay them against the backend
/// in order.
class SyncQueueDao {
  final DBHelper _db;

  SyncQueueDao(this._db);

  static const table = 'sync_queue';

  /// SQL to create the sync_queue table (called during DB migration).
  static const createTableSQL = '''
    CREATE TABLE $table (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      module      TEXT    NOT NULL,
      operation   TEXT    NOT NULL,
      local_id    INTEGER NOT NULL,
      payload     TEXT,
      created_at  TEXT    NOT NULL
    )
  ''';

  // ── Enqueue ──────────────────────────────────────────────────

  /// Add a change to the sync queue.
  Future<int> enqueue(SyncQueueEntry entry) =>
      _db.insert(table, entry.toMap());

  // ── Query ────────────────────────────────────────────────────

  /// All pending entries, oldest first (FIFO).
  Future<List<SyncQueueEntry>> fetchAll() async {
    final rows = await _db.queryAll(table, orderBy: 'created_at ASC');
    return rows.map(SyncQueueEntry.fromMap).toList();
  }

  /// Pending entries for a specific module.
  Future<List<SyncQueueEntry>> fetchByModule(String module) async {
    final rows = await _db.queryAll(
      table,
      where: 'module = ?',
      whereArgs: [module],
      orderBy: 'created_at ASC',
    );
    return rows.map(SyncQueueEntry.fromMap).toList();
  }

  /// Number of entries still in the queue.
  Future<int> pendingCount() async {
    final db = await _db.database;
    final result =
        await db.rawQuery('SELECT COUNT(*) AS cnt FROM $table');
    return (result.first['cnt'] as int?) ?? 0;
  }

  // ── Dequeue ──────────────────────────────────────────────────

  /// Remove a single entry after it has been successfully synced.
  Future<void> remove(int id) => _db.delete(table, id: id).then((_) {});

  /// Remove all entries (e.g. after a full sync or reset).
  Future<void> clear() async {
    final db = await _db.database;
    await db.delete(table);
  }
}
