import '../database/db_helper.dart';
import '../models/expense.dart';

class ExpenseRepository {
  final DBHelper _db;
  ExpenseRepository(this._db);

  Future<int> add(Expense expense) => _db.insert('expenses', expense.toMap());

  /// Returns all non-deleted expenses (offline-first: excludes soft-deleted).
  Future<List<Expense>> getAll() async {
    final rows = await _db.queryAll(
      'expenses',
      where: "sync_status != 'deleted'",
      orderBy: 'date DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<List<Expense>> getByFamilyId(int familyId) async {
    final rows = await _db.queryAll(
      'expenses',
      where: "family_id = ? AND sync_status != 'deleted'",
      whereArgs: [familyId],
      orderBy: 'date DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<List<Expense>> getByCategory(String category) async {
    final rows = await _db.queryAll(
      'expenses',
      where: "category = ? AND sync_status != 'deleted'",
      whereArgs: [category],
      orderBy: 'date DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<List<Expense>> getByCategoryInFamily(
    String category,
    int familyId,
  ) async {
    final rows = await _db.queryAll(
      'expenses',
      where: "family_id = ? AND category = ? AND sync_status != 'deleted'",
      whereArgs: [familyId, category],
      orderBy: 'date DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<double> totalAmount() async {
    final all = await getAll();
    return all.fold<double>(0.0, (sum, e) => sum + e.amount);
  }

  Future<void> update(Expense expense) =>
      _db.update('expenses', expense.toMap(), id: expense.id!);

  Future<void> delete(int id) => _db.delete('expenses', id: id);

  /// Marks an expense as deleted locally (for later sync), rather than removing it.
  Future<void> softDelete(int id) async {
    final db = await _db.database;
    await db.update(
      'expenses',
      {
        'sync_status': 'deleted',
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Returns entries that need to be synced (pending or deleted).
  Future<List<Expense>> getPending() async {
    final rows = await _db.queryAll(
      'expenses',
      where: "sync_status != 'synced'",
      orderBy: 'updated_at DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<int> pendingCount() async {
    final pending = await getPending();
    return pending.length;
  }

  /// Marks an entry as synced after a successful remote push.
  Future<void> markSynced(int id) async {
    final db = await _db.database;
    await db.update(
      'expenses',
      {'sync_status': 'synced'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Hard-deletes all soft-deleted entries that have been synced to the remote.
  Future<void> purgeSynced() async {
    final db = await _db.database;
    await db.delete('expenses', where: "sync_status = 'deleted'");
  }

  Future<List<Expense>> updatedSince(DateTime since) async {
    final rows = await _db.queryUpdatedSince('expenses', since);
    return rows.map(Expense.fromMap).toList();
  }
}
