import '../database/db_helper.dart';
import '../models/budget_entry.dart';

/// Offline-first SQLite repository for [BudgetEntry] records.
///
/// Uses the shared [DBHelper] and follows the same CRUD + sync-ready pattern
/// as the other repositories in the project.
class BudgetEntryRepository {
  final DBHelper _db;

  BudgetEntryRepository(this._db);

  // ---------------------------------------------------------------------------
  // Create
  // ---------------------------------------------------------------------------

  Future<int> add(BudgetEntry entry) =>
      _db.insert('budget_entries', entry.toMap());

  // ---------------------------------------------------------------------------
  // Read
  // ---------------------------------------------------------------------------

  Future<List<BudgetEntry>> getAll() async {
    final rows = await _db.queryAll('budget_entries', orderBy: 'date DESC');
    return rows.map(BudgetEntry.fromMap).toList();
  }

  Future<List<BudgetEntry>> getByFamilyId(int familyId) async {
    final rows = await _db.queryAll(
      'budget_entries',
      where: 'family_id = ?',
      whereArgs: [familyId],
      orderBy: 'date DESC',
    );
    return rows.map(BudgetEntry.fromMap).toList();
  }

  Future<List<BudgetEntry>> getByCategory(String category) async {
    final rows = await _db.queryAll(
      'budget_entries',
      where: 'category = ?',
      whereArgs: [category],
      orderBy: 'date DESC',
    );
    return rows.map(BudgetEntry.fromMap).toList();
  }

  Future<double> totalAllocated() async {
    final all = await getAll();
    return all.fold<double>(0.0, (sum, e) => sum + e.allocatedAmount);
  }

  Future<double> totalAllocatedForFamily(int familyId) async {
    final all = await getByFamilyId(familyId);
    return all.fold<double>(0.0, (sum, e) => sum + e.allocatedAmount);
  }

  // ---------------------------------------------------------------------------
  // Update
  // ---------------------------------------------------------------------------

  Future<void> update(BudgetEntry entry) =>
      _db.update('budget_entries', entry.toMap(), id: entry.id!);

  // ---------------------------------------------------------------------------
  // Delete
  // ---------------------------------------------------------------------------

  Future<void> delete(int id) => _db.delete('budget_entries', id: id);

  // ---------------------------------------------------------------------------
  // Sync support
  // ---------------------------------------------------------------------------

  Future<List<BudgetEntry>> updatedSince(DateTime since) async {
    final rows = await _db.queryUpdatedSince('budget_entries', since);
    return rows.map(BudgetEntry.fromMap).toList();
  }
}
