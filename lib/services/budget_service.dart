import '../models/budget_entry.dart';
import '../models/expense.dart';
import '../repositories/budget_entry_repository.dart';
import '../repositories/expense_repository.dart';
import '../repositories/goal_repository.dart';
import 'role_service.dart';

/// Business-logic layer for the household budget module.
///
/// Wraps [ExpenseRepository] and [GoalRepository] so the UI never talks to
/// repositories directly. Also manages in-memory [BudgetEntry] allocations
/// (ready to be persisted once a `budget_entries` table is added).
class BudgetService {
  final ExpenseRepository _expenseRepo;
  final GoalRepository _goalRepo;
  final BudgetEntryRepository _budgetEntryRepo;
  final RoleService? _roles;

  static const List<String> defaultCategories = [
    'school',
    'medicine',
    'food',
    'transport',
    'activities/clubs',
    'other',
  ];

  BudgetService(
    this._expenseRepo,
    this._goalRepo,
    this._budgetEntryRepo, {
    RoleService? roles,
  }) : _roles = roles;

  // ---------------------------------------------------------------------------
  // Monthly budget limit (in-memory; ready to persist in a settings table)
  // ---------------------------------------------------------------------------

  double _monthlyBudgetLimit = 0;

  double get monthlyBudgetLimit => _monthlyBudgetLimit;

  set monthlyBudgetLimit(double value) {
    if (value >= 0) _monthlyBudgetLimit = value;
  }

  // ---------------------------------------------------------------------------
  // Budget entries (allocations)
  // ---------------------------------------------------------------------------

  Future<List<BudgetEntry>> loadBudgetEntries() async {
    final familyId = _roles?.currentMember?.familyId;
    if (familyId == null) return _budgetEntryRepo.getAll();
    return _budgetEntryRepo.getByFamilyId(familyId);
  }

  Future<double> totalAllocated() {
    final familyId = _roles?.currentMember?.familyId;
    if (familyId == null) return _budgetEntryRepo.totalAllocated();
    return _budgetEntryRepo.totalAllocatedForFamily(familyId);
  }

  Future<void> addBudgetEntry(BudgetEntry entry) =>
      _budgetEntryRepo.add(_withFamilyBudgetEntry(entry)).then((_) {});

  Future<void> updateBudgetEntry(BudgetEntry entry) =>
      _budgetEntryRepo.update(_withFamilyBudgetEntry(entry));

  Future<void> deleteBudgetEntry(int id) => _budgetEntryRepo.delete(id);

  // ---------------------------------------------------------------------------
  // Expenses
  // ---------------------------------------------------------------------------

  Future<List<Expense>> loadExpenses() => _expenseRepo.getAll();

  Future<List<Expense>> loadExpensesByCategory(String category) =>
      _expenseRepo.getByCategory(category);

  Future<void> addExpense(Expense expense) =>
      _expenseRepo.add(_withFamily(expense)).then((_) {});

  Future<void> updateExpense(Expense expense) => _expenseRepo.update(expense);

  Future<void> deleteExpense(int id) => _expenseRepo.softDelete(id);

  /// Hard-deletes (for cleanup after sync).
  Future<void> hardDeleteExpense(int id) => _expenseRepo.delete(id);

  Future<int> pendingSyncCount() => _expenseRepo.pendingCount();

  Future<List<Expense>> pendingExpenses() => _expenseRepo.getPending();

  Future<void> markExpenseSynced(int id) => _expenseRepo.markSynced(id);

  Future<double> totalExpenses() => _expenseRepo.totalAmount();

  double calculateTotalExpenses(List<Expense> expenses) =>
      expenses.fold(0, (sum, e) => sum + e.amount);

  Map<String, double> expensesByCategory(List<Expense> expenses) {
    final map = <String, double>{};
    for (final e in expenses) {
      map[e.category] = (map[e.category] ?? 0) + e.amount;
    }
    return map;
  }

  /// Percentage of total allocation spent. Returns 0–1+.
  Future<double> budgetUsage(List<Expense> expenses) async {
    final allocated = await totalAllocated();
    if (allocated == 0) return 0;
    return calculateTotalExpenses(expenses) / allocated;
  }

  // ---------------------------------------------------------------------------
  // Goals
  // ---------------------------------------------------------------------------

  Future<List<Goal>> loadGoals() async {
    final familyId = _roles?.currentMember?.familyId;
    if (familyId == null) return _goalRepo.getAll();
    return _goalRepo.getByFamilyId(familyId);
  }

  Future<void> addGoal(Goal goal) =>
      _goalRepo.add(_withFamilyGoal(goal)).then((_) {});

  Future<void> updateGoal(Goal goal) => _goalRepo.update(_withFamilyGoal(goal));

  Future<void> deleteGoal(int id) => _goalRepo.delete(id);

  // ---------------------------------------------------------------------------
  // Combined load
  // ---------------------------------------------------------------------------

  /// Loads all budget data in one call. No demo money is seeded.
  Future<BudgetData> loadAll() async {
    final familyId = _roles?.currentMember?.familyId;
    final expenses =
        familyId == null
            ? await loadExpenses()
            : await _expenseRepo.getByFamilyId(familyId);
    final goals =
        familyId == null
            ? await _goalRepo.getAll()
            : await _goalRepo.getByFamilyId(familyId);
    final budgetEntries =
        familyId == null
            ? await _budgetEntryRepo.getAll()
            : await _budgetEntryRepo.getByFamilyId(familyId);

    final pendingCount = await _expenseRepo.pendingCount();

    return BudgetData(
      expenses: expenses,
      goals: goals,
      budgetEntries: budgetEntries,
      monthlyBudgetLimit: _monthlyBudgetLimit,
      pendingSyncCount: pendingCount,
    );
  }

  Expense _withFamily(Expense expense) {
    final familyId = _roles?.currentMember?.familyId;
    if (familyId == null || expense.familyId != null) return expense;
    return expense.copyWith(familyId: familyId);
  }

  BudgetEntry _withFamilyBudgetEntry(BudgetEntry entry) {
    final familyId = _roles?.currentMember?.familyId;
    if (familyId == null || entry.familyId != null) return entry;
    return entry.copyWith(familyId: familyId);
  }

  Goal _withFamilyGoal(Goal goal) {
    final familyId = _roles?.currentMember?.familyId;
    if (familyId == null || goal.familyId != null) return goal;
    return goal.copyWith(familyId: familyId);
  }
}

/// Immutable snapshot of all budget data for the UI.
class BudgetData {
  final List<Expense> expenses;
  final List<Goal> goals;
  final List<BudgetEntry> budgetEntries;
  final double monthlyBudgetLimit;
  final int pendingSyncCount;

  const BudgetData({
    required this.expenses,
    required this.goals,
    required this.budgetEntries,
    required this.monthlyBudgetLimit,
    this.pendingSyncCount = 0,
  });

  BudgetData copyWith({
    List<Expense>? expenses,
    List<Goal>? goals,
    List<BudgetEntry>? budgetEntries,
    double? monthlyBudgetLimit,
    int? pendingSyncCount,
  }) => BudgetData(
    expenses: expenses ?? this.expenses,
    goals: goals ?? this.goals,
    budgetEntries: budgetEntries ?? this.budgetEntries,
    monthlyBudgetLimit: monthlyBudgetLimit ?? this.monthlyBudgetLimit,
    pendingSyncCount: pendingSyncCount ?? this.pendingSyncCount,
  );

  double get totalExpenses => expenses.fold(0, (sum, e) => sum + e.amount);

  double get totalAllocated =>
      budgetEntries.fold(0, (sum, e) => sum + e.allocatedAmount);

  double get budgetUsage =>
      totalAllocated == 0 ? 0 : totalExpenses / totalAllocated;

  Map<String, double> get expensesByCategory {
    final map = <String, double>{};
    for (final e in expenses) {
      map[e.category] = (map[e.category] ?? 0) + e.amount;
    }
    return map;
  }

  /// Expenses that fall within the current calendar month.
  List<Expense> get currentMonthExpenses {
    final now = DateTime.now();
    return expenses
        .where((e) => e.date.year == now.year && e.date.month == now.month)
        .toList();
  }

  double get currentMonthTotal =>
      currentMonthExpenses.fold(0, (sum, e) => sum + e.amount);

  Map<String, double> get currentMonthByCategory {
    final map = <String, double>{};
    for (final e in currentMonthExpenses) {
      map[e.category] = (map[e.category] ?? 0) + e.amount;
    }
    return map;
  }

  /// The category with the highest total spending, or `null` when empty.
  MapEntry<String, double>? get highestCategory {
    final cats = expensesByCategory;
    if (cats.isEmpty) return null;
    return cats.entries.reduce((a, b) => a.value >= b.value ? a : b);
  }

  /// The category with the highest spending this month, or `null` when empty.
  MapEntry<String, double>? get highestMonthlyCategory {
    final cats = currentMonthByCategory;
    if (cats.isEmpty) return null;
    return cats.entries.reduce((a, b) => a.value >= b.value ? a : b);
  }

  double get monthlyRemaining => monthlyBudgetLimit - currentMonthTotal;

  bool get isOverBudget => currentMonthTotal > monthlyBudgetLimit;

  double get monthlyUsageRatio =>
      monthlyBudgetLimit > 0 ? currentMonthTotal / monthlyBudgetLimit : 0;
}
