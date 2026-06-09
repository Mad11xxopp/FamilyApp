import '../database/allowance_dao.dart';
import '../database/db_helper.dart';
import '../repositories/allowance_repository.dart';
import '../models/allowance.dart';
import 'audit_log_service.dart';

/// Service for managing allowance / pocket money for children
class AllowanceService {
  AllowanceRepository? _repository;
  bool _initialized;
  final AuditLogService? _auditLog;

  AllowanceService({AllowanceRepository? repository, AuditLogService? auditLog})
    : _repository = repository,
      _auditLog = auditLog,
      _initialized = repository != null;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;

    final db = await DBHelper.instance.database;
    final allowanceDao = AllowanceDao(db);
    final transactionDao = AllowanceTransactionDao(db);
    _repository = AllowanceRepository(allowanceDao, transactionDao);
    _initialized = true;
  }

  AllowanceRepository get repository => _repository!;

  // ── Allowance queries ──────────────────────────────────────

  /// Get all allowances
  Future<List<Allowance>> getAllAllowances() async {
    await _ensureInitialized();
    return repository.getAllAllowances();
  }

  /// Get allowance for a specific child
  Future<Allowance?> getAllowanceForChild(int childId) async {
    await _ensureInitialized();
    return repository.getAllowanceForChild(childId);
  }

  /// Get allowance by ID
  Future<Allowance?> getAllowanceById(int id) async {
    await _ensureInitialized();
    return repository.getAllowanceById(id);
  }

  /// Get all allowances for a parent
  Future<List<Allowance>> getAllowancesForParent(int parentId) async {
    await _ensureInitialized();
    return repository.getAllowancesForParent(parentId);
  }

  /// Get all allowances where child is over budget
  Future<List<Allowance>> getAllowancesOverBudget() async {
    await _ensureInitialized();
    return repository.getAllowancesOverBudget();
  }

  /// Get allowances updated since a timestamp (for sync)
  Future<List<Allowance>> getUpdatedSince(DateTime since) async {
    await _ensureInitialized();
    return repository.getUpdatedSince(since);
  }

  // ── Allowance mutations ────────────────────────────────────

  /// Create new allowance for a child
  Future<int> createAllowance({
    required int childId,
    required int parentId,
    required double weeklyAmount,
    double monthlySpendingLimit = 0,
    double singleTransactionLimit = 0,
  }) async {
    await _ensureInitialized();
    final id = await repository.createAllowance(
      childId,
      parentId,
      weeklyAmount,
      monthlySpendingLimit: monthlySpendingLimit,
      singleTransactionLimit: singleTransactionLimit,
    );
    await _auditLog?.record(
      action: 'create',
      targetType: 'allowance',
      targetId: id,
      summary: 'Создан счет карманных денег для ребенка #$childId',
    );
    return id;
  }

  /// Create an allowance if missing, otherwise update the weekly limit.
  Future<Allowance> createOrUpdateAllowance({
    required int childId,
    required int parentId,
    required double weeklyAmount,
    double? monthlySpendingLimit,
    double? singleTransactionLimit,
  }) async {
    await _ensureInitialized();
    final allowance = await repository.createOrUpdateAllowance(
      childId,
      parentId,
      weeklyAmount,
      monthlySpendingLimit: monthlySpendingLimit,
      singleTransactionLimit: singleTransactionLimit,
    );
    await _auditLog?.record(
      action: 'update',
      targetType: 'allowance',
      targetId: allowance.id,
      summary: 'Обновлены лимиты карманных денег для ребенка #$childId',
    );
    return allowance;
  }

  /// Update allowance (e.g., change weekly amount)
  Future<void> updateAllowance(Allowance allowance) async {
    await _ensureInitialized();
    await repository.updateAllowance(allowance);
    await _auditLog?.record(
      action: 'update',
      targetType: 'allowance',
      targetId: allowance.id,
      summary: 'Обновлен счет карманных денег ребенка #${allowance.childId}',
    );
  }

  /// Delete allowance
  Future<void> deleteAllowance(int id) async {
    await _ensureInitialized();
    await repository.deleteAllowance(id);
    await _auditLog?.record(
      action: 'delete',
      targetType: 'allowance',
      targetId: id,
      summary: 'Удален счет карманных денег',
    );
  }

  /// Add credit to allowance (manual credit from parent)
  Future<void> creditAllowance(
    int allowanceId,
    double amount, {
    String? description,
  }) async {
    await _ensureInitialized();
    await repository.creditAllowance(
      allowanceId,
      amount,
      description: description,
    );
    await _auditLog?.record(
      action: 'credit',
      targetType: 'allowance',
      targetId: allowanceId,
      summary: 'Пополнение карманных денег на ${amount.toStringAsFixed(0)}',
    );
  }

  /// Add debit from allowance (child spent money)
  Future<void> debitAllowance(
    int allowanceId,
    double amount, {
    String? description,
  }) async {
    await _ensureInitialized();
    await repository.debitAllowance(
      allowanceId,
      amount,
      description: description,
    );
    await _auditLog?.record(
      action: 'debit',
      targetType: 'allowance',
      targetId: allowanceId,
      summary: 'Записана трата ребенка на ${amount.toStringAsFixed(0)}',
    );
  }

  /// Credit allowance for completed chore (automatic from chore completion)
  Future<void> creditChoreCompletion(
    int allowanceId,
    double amount, {
    required int choreId,
    String? choreTitle,
  }) async {
    await _ensureInitialized();
    await repository.creditChoreCompletion(
      allowanceId,
      amount,
      choreId: choreId,
      choreTitle: choreTitle,
    );
    await _auditLog?.record(
      action: 'chore_reward',
      targetType: 'allowance',
      targetId: allowanceId,
      summary: 'Начислена награда за задачу на ${amount.toStringAsFixed(0)}',
    );
  }

  // ── Transaction queries ────────────────────────────────────

  /// Get all transactions for an allowance
  Future<List<AllowanceTransaction>> getTransactionsForAllowance(
    int allowanceId,
  ) async {
    await _ensureInitialized();
    return repository.getTransactionsForAllowance(allowanceId);
  }

  /// Get transactions by type for an allowance
  Future<List<AllowanceTransaction>> getTransactionsByType(
    int allowanceId,
    String type,
  ) async {
    await _ensureInitialized();
    return repository.getTransactionsByType(allowanceId, type);
  }

  /// Get transactions for a specific month
  Future<List<AllowanceTransaction>> getTransactionsForMonth(
    int allowanceId,
    int year,
    int month,
  ) async {
    await _ensureInitialized();
    return repository.getTransactionsForMonth(allowanceId, year, month);
  }

  /// Get transaction by ID
  Future<AllowanceTransaction?> getTransactionById(int id) async {
    await _ensureInitialized();
    return repository.getTransactionById(id);
  }

  /// Delete transaction
  Future<void> deleteTransaction(int id) async {
    await _ensureInitialized();
    return repository.deleteTransaction(id);
  }

  /// Get total spent this month
  Future<double> getTotalSpentThisMonth(int allowanceId) async {
    await _ensureInitialized();
    return repository.getTotalSpentThisMonth(allowanceId);
  }

  /// Get total earned this month
  Future<double> getTotalEarnedThisMonth(int allowanceId) async {
    await _ensureInitialized();
    return repository.getTotalEarnedThisMonth(allowanceId);
  }
}
