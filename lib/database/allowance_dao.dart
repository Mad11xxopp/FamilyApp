import 'package:sqflite/sqflite.dart';
import '../models/allowance.dart';

/// Data Access Object for Allowance table
class AllowanceDao {
  final Database _db;

  AllowanceDao(this._db);

  /// Insert a new allowance
  Future<int> insert(Allowance allowance) async {
    return await _db.insert(
      'allowance',
      allowance.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  /// Query all allowances
  Future<List<Allowance>> queryAll() async {
    final maps = await _db.query('allowance', orderBy: 'created_at DESC');
    return maps.map((m) => Allowance.fromMap(m)).toList();
  }

  /// Query allowance for a specific child
  Future<Allowance?> queryByChildId(int childId) async {
    final maps = await _db.query(
      'allowance',
      where: 'child_id = ?',
      whereArgs: [childId],
    );
    if (maps.isEmpty) return null;
    return Allowance.fromMap(maps.first);
  }

  /// Query by ID
  Future<Allowance?> queryById(int id) async {
    final maps = await _db.query('allowance', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return Allowance.fromMap(maps.first);
  }

  /// Query all allowances for a parent
  Future<List<Allowance>> queryByParentId(int parentId) async {
    final maps = await _db.query(
      'allowance',
      where: 'parent_id = ?',
      whereArgs: [parentId],
      orderBy: 'created_at DESC',
    );
    return maps.map((m) => Allowance.fromMap(m)).toList();
  }

  /// Update an allowance
  Future<void> update(Allowance allowance) async {
    await _db.update(
      'allowance',
      allowance.toMap(includeId: true),
      where: 'id = ?',
      whereArgs: [allowance.id],
    );
  }

  /// Delete an allowance
  Future<void> delete(int id) async {
    await _db.delete('allowance', where: 'id = ?', whereArgs: [id]);
  }

  /// Credit amount to allowance
  Future<void> addCredit(int allowanceId, double amount) async {
    final allowance = await queryById(allowanceId);
    if (allowance == null) return;

    final updated = allowance.copyWith(
      currentBalance: allowance.currentBalance + amount,
      monthEarned: allowance.monthEarned + amount,
      updatedAt: DateTime.now().toIso8601String(),
    );
    await update(updated);
  }

  /// Debit amount from allowance
  Future<void> addDebit(int allowanceId, double amount) async {
    final allowance = await queryById(allowanceId);
    if (allowance == null) return;
    if (amount > allowance.currentBalance) {
      throw StateError('Недостаточно денег на счёте ребёнка.');
    }
    if (allowance.exceedsSingleTransactionLimit(amount)) {
      throw StateError('Сумма выше лимита одной покупки ребенка.');
    }
    if (allowance.exceedsMonthlySpendingLimit(amount)) {
      throw StateError('Эта трата превысит месячный лимит ребенка.');
    }

    final updated = allowance.copyWith(
      currentBalance: allowance.currentBalance - amount,
      monthSpent: allowance.monthSpent + amount,
      updatedAt: DateTime.now().toIso8601String(),
    );
    await update(updated);
  }

  /// Get allowances over budget (month_spent > weekly_amount)
  Future<List<Allowance>> queryOverBudget() async {
    final maps = await _db.rawQuery(
      'SELECT * FROM allowance WHERE month_spent > weekly_amount',
    );
    return maps.map((m) => Allowance.fromMap(m)).toList();
  }

  /// Get updated allowances since a timestamp (for sync)
  Future<List<Allowance>> queryUpdatedSince(DateTime since) async {
    final isoString = since.toIso8601String();
    final maps = await _db.query(
      'allowance',
      where: 'updated_at > ?',
      whereArgs: [isoString],
      orderBy: 'updated_at DESC',
    );
    return maps.map((m) => Allowance.fromMap(m)).toList();
  }
}

/// Data Access Object for AllowanceTransaction table
class AllowanceTransactionDao {
  final Database _db;

  AllowanceTransactionDao(this._db);

  /// Insert a new transaction
  Future<int> insert(AllowanceTransaction transaction) async {
    return await _db.insert(
      'allowance_transactions',
      transaction.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  /// Query all transactions for an allowance
  Future<List<AllowanceTransaction>> queryByAllowanceId(int allowanceId) async {
    final maps = await _db.query(
      'allowance_transactions',
      where: 'allowance_id = ?',
      whereArgs: [allowanceId],
      orderBy: 'transaction_date DESC',
    );
    return maps.map((m) => AllowanceTransaction.fromMap(m)).toList();
  }

  /// Query transactions by type
  Future<List<AllowanceTransaction>> queryByType(
    int allowanceId,
    String type,
  ) async {
    final maps = await _db.query(
      'allowance_transactions',
      where: 'allowance_id = ? AND type = ?',
      whereArgs: [allowanceId, type],
      orderBy: 'transaction_date DESC',
    );
    return maps.map((m) => AllowanceTransaction.fromMap(m)).toList();
  }

  /// Query recent transactions for a month
  Future<List<AllowanceTransaction>> queryByMonth(
    int allowanceId,
    int year,
    int month,
  ) async {
    final startDate = DateTime(year, month, 1).toIso8601String();
    final endDate = DateTime(year, month + 1, 1).toIso8601String();

    final maps = await _db.query(
      'allowance_transactions',
      where:
          'allowance_id = ? AND transaction_date >= ? AND transaction_date < ?',
      whereArgs: [allowanceId, startDate, endDate],
      orderBy: 'transaction_date DESC',
    );
    return maps.map((m) => AllowanceTransaction.fromMap(m)).toList();
  }

  /// Query by ID
  Future<AllowanceTransaction?> queryById(int id) async {
    final maps = await _db.query(
      'allowance_transactions',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isEmpty) return null;
    return AllowanceTransaction.fromMap(maps.first);
  }

  /// Delete transaction
  Future<void> delete(int id) async {
    await _db.delete(
      'allowance_transactions',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Get total spent this month for an allowance
  Future<double> getTotalSpentThisMonth(int allowanceId) async {
    final result = await _db.rawQuery(
      '''SELECT SUM(amount) as total FROM allowance_transactions 
         WHERE allowance_id = ? AND type = 'debit'
         AND strftime('%Y-%m', transaction_date) = strftime('%Y-%m', 'now')''',
      [allowanceId],
    );
    if (result.isEmpty) return 0;
    return (result.first['total'] as num?)?.toDouble() ?? 0;
  }

  /// Get total earned this month for an allowance
  Future<double> getTotalEarnedThisMonth(int allowanceId) async {
    final result = await _db.rawQuery(
      '''SELECT SUM(amount) as total FROM allowance_transactions 
         WHERE allowance_id = ? AND (type = 'credit' OR type = 'chore_completion')
         AND strftime('%Y-%m', transaction_date) = strftime('%Y-%m', 'now')''',
      [allowanceId],
    );
    if (result.isEmpty) return 0;
    return (result.first['total'] as num?)?.toDouble() ?? 0;
  }
}
