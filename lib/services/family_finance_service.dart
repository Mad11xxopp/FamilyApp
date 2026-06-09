import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/allowance.dart';
import '../models/chore.dart';
import '../models/expense.dart';
import '../models/family_finance.dart';
import 'allowance_service.dart';
import 'role_service.dart';

class FamilyFinanceService {
  final DBHelper _db;
  final RoleService _roles;
  final AllowanceService _allowanceService;

  FamilyFinanceService({
    required DBHelper db,
    required RoleService roles,
    required AllowanceService allowanceService,
  }) : _db = db,
       _roles = roles,
       _allowanceService = allowanceService;

  int get _familyId {
    final familyId = _roles.currentMember?.familyId;
    if (familyId == null) {
      throw StateError('Family budget requires an active family.');
    }
    return familyId;
  }

  bool get canManage =>
      _roles.can(Permission.addBudget) || _roles.can(Permission.editBudget);

  Future<FamilyFinanceSummary> loadSummary() async {
    final familyId = _familyId;
    final childView = _roles.currentRole == FamilyRole.child;
    final sqlite = await _db.database;
    final balanceRows =
        childView
            ? <Map<String, Object?>>[]
            : await sqlite.query(
              'family_balance',
              where: 'family_id = ?',
              whereArgs: [familyId],
              limit: 1,
            );
    final balance =
        balanceRows.isEmpty ? null : FamilyBalance.fromMap(balanceRows.first);

    final expenseRows =
        childView
            ? <Map<String, Object?>>[]
            : await sqlite.query(
              'expenses',
              where: "family_id = ? AND sync_status != 'deleted'",
              whereArgs: [familyId],
              orderBy: 'date DESC',
            );
    final expenses = expenseRows.map(Expense.fromMap).toList();

    final budgetRows =
        childView
            ? <Map<String, Object?>>[]
            : await sqlite.query(
              'budget_entries',
              where: 'family_id = ?',
              whereArgs: [familyId],
            );
    final budgetPlannedExpenses = budgetRows.fold<double>(
      0,
      (sum, row) => sum + ((row['allocated_amount'] as num?)?.toDouble() ?? 0),
    );
    final monthExpenses = _currentMonthExpenses(expenses);
    final plannedExpenses =
        budgetPlannedExpenses + _plannedExpenses(monthExpenses);

    final allowances = await _visibleAllowances(familyId);
    final allowanceProjection = _projectAllowancesToMonthEnd(allowances);
    final recurringExpenses = _recurringExpenses(monthExpenses);
    final forecast = _forecast(
      currentBalance: balance?.amount ?? 0,
      plannedExpenses: plannedExpenses,
      allowances: allowanceProjection,
      recurringExpenses: recurringExpenses,
    );

    final historyRows =
        childView
            ? <Map<String, Object?>>[]
            : await sqlite.query(
              'balance_transactions',
              where: 'family_id = ?',
              whereArgs: [familyId],
              orderBy: 'created_at DESC',
              limit: 20,
            );

    return FamilyFinanceSummary(
      balance: balance,
      expenses: expenses,
      allowances: allowances,
      balanceHistory: historyRows.map(BalanceTransaction.fromMap).toList(),
      childLimits: await _childLimits(familyId, allowances),
      pendingChoreRewards:
          childView ? const [] : await _pendingChoreRewards(familyId),
      forecast: forecast,
    );
  }

  Future<void> setBalance(double amount, {String? description}) async {
    _assertParent();
    _assertNonNegative(amount);
    final familyId = _familyId;
    final now = DateTime.now().toIso8601String();
    final current = await _currentBalanceRow(familyId);
    final previous = (current?['amount'] as num?)?.toDouble() ?? 0;

    await _saveBalance(
      familyId: familyId,
      amount: amount,
      createdAt: _dateOrNow(current?['created_at'], now),
      updatedAt: now,
    );

    await _recordBalanceTransaction(
      familyId: familyId,
      type: 'set',
      amount: amount - previous,
      balanceAfter: amount,
      description: description ?? 'Family budget set',
    );
  }

  Future<void> increaseBalance(double amount, {String? description}) =>
      _adjustBalance(
        amount,
        type: 'increase',
        description: description ?? 'Family money added',
      );

  Future<void> decreaseBalance(double amount, {String? description}) =>
      _adjustBalance(
        -amount,
        type: 'decrease',
        description: description ?? 'Family money decreased',
      );

  Future<void> addExpense({
    required String title,
    required String category,
    required double amount,
  }) async {
    _assertParent();
    _assertPositive(amount);
    final normalizedCategory = _normalizeCategory(category);
    final familyId = _familyId;
    final now = DateTime.now();
    final expense = Expense(
      name: title.trim().isEmpty ? normalizedCategory : title.trim(),
      category: normalizedCategory,
      amount: amount,
      familyId: familyId,
      date: now,
      syncStatus: 'pending',
    );
    await _db.insert('expenses', expense.toMap());
  }

  Future<void> recordFoodPurchase({
    required String title,
    required double amount,
  }) async {
    _assertParent();
    _assertPositive(amount);
    final familyId = _familyId;
    final sqlite = await _db.database;
    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    final expenseTitle = title.trim().isEmpty ? 'Food order' : title.trim();

    await sqlite.transaction((txn) async {
      final currentRows = await txn.query(
        'family_balance',
        where: 'family_id = ?',
        whereArgs: [familyId],
        limit: 1,
      );
      final current =
          currentRows.isEmpty
              ? null
              : (currentRows.first['amount'] as num?)?.toDouble() ?? 0;
      final currentAmount = current ?? 0;
      final nextAmount = currentAmount - amount;
      if (nextAmount < 0) {
        throw StateError('Family budget is not enough for this food order.');
      }
      if (currentRows.isEmpty) {
        await txn.insert('family_balance', {
          'family_id': familyId,
          'amount': nextAmount,
          'currency': 'KZT',
          'created_at': nowIso,
          'updated_at': nowIso,
        });
      } else {
        await txn.update(
          'family_balance',
          {'amount': nextAmount, 'currency': 'KZT', 'updated_at': nowIso},
          where: 'family_id = ?',
          whereArgs: [familyId],
        );
      }
      await txn.insert('balance_transactions', {
        'family_id': familyId,
        'type': 'decrease',
        'amount': -amount,
        'balance_after': nextAmount,
        'description': expenseTitle,
        'created_at': nowIso,
      });
      await txn.insert('expenses', {
        'name': expenseTitle,
        'category': 'food',
        'amount': amount,
        'date': nowIso,
        'family_id': familyId,
        'sync_status': 'pending',
        'created_at': nowIso,
        'updated_at': nowIso,
      });
    });
  }

  Future<void> setChildLimit({
    required int childId,
    required double monthlyLimit,
  }) async {
    _assertParent();
    _assertNonNegative(monthlyLimit);
    final familyId = _familyId;
    final sqlite = await _db.database;
    final now = DateTime.now().toIso8601String();
    final existing = await sqlite.query(
      'child_limits',
      where: 'family_id = ? AND child_id = ?',
      whereArgs: [familyId, childId],
      limit: 1,
    );
    await sqlite.insert('child_limits', {
      'family_id': familyId,
      'child_id': childId,
      'monthly_limit': monthlyLimit,
      'used_amount': existing.isEmpty ? 0 : existing.first['used_amount'],
      'created_at': existing.isEmpty ? now : existing.first['created_at'],
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<AllowanceWhatIfResult> calculateAllowance({
    required double amountPerChild,
    required int childCount,
  }) async {
    _assertNonNegative(amountPerChild);
    if (childCount < 0) {
      throw ArgumentError('Child count cannot be negative.');
    }
    final summary = await loadSummary();
    final total = amountPerChild * childCount;
    return AllowanceWhatIfResult(
      amountPerChild: amountPerChild,
      childCount: childCount,
      totalAllowanceCost: total,
      remainingFamilyBalance: summary.currentBalance - total,
    );
  }

  Future<void> payAllowance({
    required int childId,
    required double amount,
    String? description,
  }) async {
    _assertParent();
    _assertPositive(amount);
    final familyId = _familyId;
    await _adjustBalance(
      -amount,
      type: 'allowance_payment',
      description: description ?? 'Allowance payment',
    );
    final allowance = await _ensureAllowance(childId);
    await _allowanceService.creditAllowance(
      allowance.id,
      amount,
      description: description ?? 'Parent-approved allowance',
    );
    await _tagAllowanceTransactions(familyId, allowance.id);
  }

  Future<void> approveChoreReward(int choreId) async {
    _assertParent();
    final familyId = _familyId;
    final sqlite = await _db.database;
    final rows = await sqlite.query(
      'chores',
      where:
          'id = ? AND reward_amount > 0 AND is_completed = 1 AND assigned_to_id IS NOT NULL',
      whereArgs: [choreId],
      limit: 1,
    );
    if (rows.isEmpty) throw StateError('Completed rewarded chore not found.');
    final chore = Chore.fromMap(rows.first);
    final alreadyPaid = await sqlite.query(
      'allowance_transactions',
      where: 'chore_id = ?',
      whereArgs: [chore.id],
      limit: 1,
    );
    if (alreadyPaid.isNotEmpty) return;

    await _adjustBalance(
      -chore.rewardAmount,
      type: 'allowance_payment',
      description: 'Chore reward: ${chore.title}',
    );
    final allowance = await _ensureAllowance(chore.assignedToId!);
    await _allowanceService.creditChoreCompletion(
      allowance.id,
      chore.rewardAmount,
      choreId: chore.id,
      choreTitle: chore.title,
    );
    await _tagAllowanceTransactions(familyId, allowance.id);
  }

  Future<void> _adjustBalance(
    double delta, {
    required String type,
    required String description,
  }) async {
    _assertParent();
    _assertPositive(delta.abs());
    final familyId = _familyId;
    final current = await _currentBalanceRow(familyId);
    final currentAmount = (current?['amount'] as num?)?.toDouble() ?? 0;
    final nextAmount = currentAmount + delta;
    if (nextAmount < 0) {
      throw StateError('Family budget is not enough for this payment.');
    }
    final now = DateTime.now().toIso8601String();
    await _saveBalance(
      familyId: familyId,
      amount: nextAmount,
      createdAt: _dateOrNow(current?['created_at'], now),
      updatedAt: now,
    );
    await _recordBalanceTransaction(
      familyId: familyId,
      type: type,
      amount: delta,
      balanceAfter: nextAmount,
      description: description,
    );
  }

  Future<Map<String, Object?>?> _currentBalanceRow(int familyId) async {
    final sqlite = await _db.database;
    final rows = await sqlite.query(
      'family_balance',
      where: 'family_id = ?',
      whereArgs: [familyId],
      orderBy: 'updated_at DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> _saveBalance({
    required int familyId,
    required double amount,
    required String createdAt,
    required String updatedAt,
  }) async {
    final sqlite = await _db.database;
    final updated = await sqlite.update(
      'family_balance',
      {'amount': amount, 'currency': 'KZT', 'updated_at': updatedAt},
      where: 'family_id = ?',
      whereArgs: [familyId],
    );
    if (updated > 0) return;

    await sqlite.insert('family_balance', {
      'family_id': familyId,
      'amount': amount,
      'currency': 'KZT',
      'created_at': createdAt,
      'updated_at': updatedAt,
    });
  }

  Future<void> _recordBalanceTransaction({
    required int familyId,
    required String type,
    required double amount,
    required double balanceAfter,
    required String description,
  }) async {
    final sqlite = await _db.database;
    await sqlite.insert('balance_transactions', {
      'family_id': familyId,
      'type': type,
      'amount': amount,
      'balance_after': balanceAfter,
      'description': description,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<Allowance> _ensureAllowance(int childId) async {
    final memberId = _roles.currentMember?.id;
    if (memberId == null) throw StateError('Parent account is not loaded.');
    var allowance = await _allowanceService.getAllowanceForChild(childId);
    allowance ??= await _allowanceService.createOrUpdateAllowance(
      childId: childId,
      parentId: memberId,
      weeklyAmount: 0,
    );
    return allowance;
  }

  Future<void> _tagAllowanceTransactions(int familyId, int allowanceId) async {
    final sqlite = await _db.database;
    await sqlite.update(
      'allowance_transactions',
      {'family_id': familyId},
      where: 'allowance_id = ? AND family_id IS NULL',
      whereArgs: [allowanceId],
    );
  }

  Future<List<ChildLimitStatus>> _childLimits(
    int familyId,
    List<Allowance> allowances,
  ) async {
    final sqlite = await _db.database;
    final member = _roles.currentMember;
    final childView = _roles.currentRole == FamilyRole.child;
    final children = await sqlite.query(
      'children',
      where:
          childView ? 'family_id = ? AND linked_user_id = ?' : 'family_id = ?',
      whereArgs: childView ? [familyId, member?.uid] : [familyId],
      orderBy: 'name ASC',
    );
    final limitRows = await sqlite.query(
      'child_limits',
      where: 'family_id = ?',
      whereArgs: [familyId],
    );
    final limits = {
      for (final row in limitRows) (row['child_id'] as num).toInt(): row,
    };
    final allowancesByChild = {
      for (final item in allowances) item.childId: item,
    };

    return children.map((child) {
      final childId = (child['id'] as num).toInt();
      final limitRow = limits[childId];
      final allowance = allowancesByChild[childId];
      final storedUsed = (limitRow?['used_amount'] as num?)?.toDouble() ?? 0;
      final allowanceUsed = allowance?.monthSpent ?? 0;
      return ChildLimitStatus(
        childId: childId,
        childName: child['name'] as String? ?? 'Child #$childId',
        limit: (limitRow?['monthly_limit'] as num?)?.toDouble() ?? 0,
        used: storedUsed > allowanceUsed ? storedUsed : allowanceUsed,
      );
    }).toList();
  }

  Future<List<Allowance>> _visibleAllowances(int familyId) async {
    final sqlite = await _db.database;
    final member = _roles.currentMember;
    final childRows = await sqlite.query(
      'children',
      columns: ['id'],
      where:
          _roles.currentRole == FamilyRole.child
              ? 'family_id = ? AND linked_user_id = ?'
              : 'family_id = ?',
      whereArgs:
          _roles.currentRole == FamilyRole.child
              ? [familyId, member?.uid]
              : [familyId],
    );
    final visibleChildIds =
        childRows.map((row) => (row['id'] as num).toInt()).toSet();
    if (visibleChildIds.isEmpty) return const [];

    final allowances = await _allowanceService.getAllAllowances();
    return allowances
        .where((allowance) => visibleChildIds.contains(allowance.childId))
        .toList();
  }

  Future<List<PendingChoreReward>> _pendingChoreRewards(int familyId) async {
    final sqlite = await _db.database;
    final rows = await sqlite.rawQuery(
      '''
      SELECT c.*, child.name AS child_name
      FROM chores c
      LEFT JOIN children child ON child.id = c.assigned_to_id
      WHERE c.reward_amount > 0
        AND c.is_completed = 1
        AND c.assigned_to_id IS NOT NULL
        AND child.family_id = ?
        AND COALESCE(c.proof_status, 'none') != 'pending'
        AND NOT EXISTS (
          SELECT 1 FROM allowance_transactions t WHERE t.chore_id = c.id
        )
      ORDER BY c.completed_at DESC
      ''',
      [familyId],
    );
    return rows
        .map(
          (row) => PendingChoreReward(
            chore: Chore.fromMap(row),
            childName: row['child_name'] as String? ?? 'Child',
          ),
        )
        .toList();
  }

  BudgetForecast _forecast({
    required double currentBalance,
    required double plannedExpenses,
    required double allowances,
    required double recurringExpenses,
  }) {
    final projected =
        currentBalance - plannedExpenses - allowances - recurringExpenses;
    final health =
        projected < 0
            ? BudgetHealth.notEnough
            : projected < currentBalance * 0.15
            ? BudgetHealth.risk
            : BudgetHealth.safe;
    return BudgetForecast(
      currentBalance: currentBalance,
      plannedExpenses: plannedExpenses,
      allowances: allowances,
      recurringExpenses: recurringExpenses,
      projectedBalance: projected,
      health: health,
    );
  }

  double _projectAllowancesToMonthEnd(List<Allowance> allowances) {
    final now = DateTime.now();
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    final daysLeft = (lastDay - now.day + 1).clamp(0, lastDay);
    final weeksLeft = daysLeft / 7;
    return allowances.fold<double>(
      0,
      (sum, item) => sum + (item.weeklyAmount * weeksLeft),
    );
  }

  List<Expense> _currentMonthExpenses(List<Expense> expenses) {
    final now = DateTime.now();
    return expenses
        .where(
          (expense) =>
              expense.date.year == now.year && expense.date.month == now.month,
        )
        .toList();
  }

  double _plannedExpenses(List<Expense> expenses) {
    return expenses
        .where((expense) => expense.category.toLowerCase() != 'other')
        .fold<double>(0, (sum, item) => sum + item.amount);
  }

  double _recurringExpenses(List<Expense> expenses) {
    return expenses
        .where((expense) => expense.category.toLowerCase() == 'other')
        .fold<double>(0, (sum, item) => sum + item.amount);
  }

  String _normalizeCategory(String category) {
    final normalized = category.trim().toLowerCase();
    if (financeExpenseCategories.contains(normalized)) return normalized;
    return 'other';
  }

  void _assertParent() {
    if (!canManage) {
      throw StateError('Only parent/admin can edit family finance.');
    }
  }

  void _assertPositive(double amount) {
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('Amount must be greater than zero.');
    }
  }

  void _assertNonNegative(double amount) {
    if (!amount.isFinite || amount < 0) {
      throw ArgumentError('Amount cannot be negative.');
    }
  }

  String _dateOrNow(Object? value, String now) {
    final text = value?.toString();
    return text == null || text.isEmpty ? now : text;
  }
}
