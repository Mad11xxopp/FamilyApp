import '../models/budget_entry.dart';
import '../models/expense.dart';
import '../repositories/budget_entry_repository.dart';
import '../repositories/expense_repository.dart';
import '../repositories/goal_repository.dart';

/// Business-logic layer for the household budget module.
///
/// Wraps [ExpenseRepository] and [GoalRepository] so the UI never talks to
/// repositories directly. Also manages in-memory [BudgetEntry] allocations
/// (ready to be persisted once a `budget_entries` table is added).
class BudgetService {
  final ExpenseRepository _expenseRepo;
  final GoalRepository _goalRepo;
  final BudgetEntryRepository _budgetEntryRepo;

  static const List<String> defaultCategories = [
    'Food',
    'Transport',
    'Entertainment',
    'Education',
    'Medical',
  ];

  BudgetService(this._expenseRepo, this._goalRepo, this._budgetEntryRepo);

  // ---------------------------------------------------------------------------
  // Monthly budget limit (in-memory; ready to persist in a settings table)
  // ---------------------------------------------------------------------------

  double _monthlyBudgetLimit = 500000;

  double get monthlyBudgetLimit => _monthlyBudgetLimit;

  set monthlyBudgetLimit(double value) {
    if (value >= 0) _monthlyBudgetLimit = value;
  }

  // ---------------------------------------------------------------------------
  // Budget entries (allocations)
  // ---------------------------------------------------------------------------

  Future<List<BudgetEntry>> loadBudgetEntries() => _budgetEntryRepo.getAll();

  Future<double> totalAllocated() => _budgetEntryRepo.totalAllocated();

  Future<void> addBudgetEntry(BudgetEntry entry) =>
      _budgetEntryRepo.add(entry).then((_) {});

  Future<void> updateBudgetEntry(BudgetEntry entry) =>
      _budgetEntryRepo.update(entry);

  Future<void> deleteBudgetEntry(int id) => _budgetEntryRepo.delete(id);

  Future<void> seedDefaultBudgetEntries() async {
    final existing = await _budgetEntryRepo.getAll();
    if (existing.isNotEmpty) return;
    await _budgetEntryRepo.add(
        BudgetEntry(title: 'Groceries & Dining', category: 'Food', allocatedAmount: 150000));
    await _budgetEntryRepo.add(
        BudgetEntry(title: 'Commute & Fuel', category: 'Transport', allocatedAmount: 80000));
    await _budgetEntryRepo.add(
        BudgetEntry(title: 'Leisure', category: 'Entertainment', allocatedAmount: 70000));
    await _budgetEntryRepo.add(
        BudgetEntry(title: 'Tuition & Books', category: 'Education', allocatedAmount: 120000));
    await _budgetEntryRepo.add(
        BudgetEntry(title: 'Health & Pharmacy', category: 'Medical', allocatedAmount: 80000));
  }

  // ---------------------------------------------------------------------------
  // Expenses
  // ---------------------------------------------------------------------------

  Future<List<Expense>> loadExpenses() => _expenseRepo.getAll();

  Future<List<Expense>> loadExpensesByCategory(String category) =>
      _expenseRepo.getByCategory(category);

  Future<void> addExpense(Expense expense) => _expenseRepo.add(expense).then((_) {});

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

  Future<void> seedDefaultExpenses() async {
    final existing = await _expenseRepo.getAll();
    if (existing.isNotEmpty) return;
    await _expenseRepo.add(Expense(name: 'Lunch', category: 'Food', amount: 1500));
    await _expenseRepo.add(Expense(name: 'Bus', category: 'Transport', amount: 800));
    await _expenseRepo.add(Expense(name: 'Movie', category: 'Entertainment', amount: 1200));
  }

  // ---------------------------------------------------------------------------
  // Goals
  // ---------------------------------------------------------------------------

  Future<List<Goal>> loadGoals() => _goalRepo.getAll();

  Future<void> addGoal(Goal goal) => _goalRepo.add(goal).then((_) {});

  Future<void> updateGoal(Goal goal) => _goalRepo.update(goal);

  Future<void> deleteGoal(int id) => _goalRepo.delete(id);

  Future<void> seedDefaultGoals() async {
    final existing = await _goalRepo.getAll();
    if (existing.isNotEmpty) return;
    await _goalRepo.add(Goal(name: 'Vacation', target: 500000, saved: 120000));
    await _goalRepo.add(Goal(name: 'New Laptop', target: 300000, saved: 80000));
  }

  // ---------------------------------------------------------------------------
  // Combined load
  // ---------------------------------------------------------------------------

  /// Loads all budget data in one call. Seeds defaults on first launch.
  Future<BudgetData> loadAll() async {
    await seedDefaultExpenses();
    await seedDefaultGoals();
    await seedDefaultBudgetEntries();

    final expenses = await loadExpenses();
    final goals = await loadGoals();
    final budgetEntries = await loadBudgetEntries();

    final pendingCount = await _expenseRepo.pendingCount();

    return BudgetData(
      expenses: expenses,
      goals: goals,
      budgetEntries: budgetEntries,
      monthlyBudgetLimit: _monthlyBudgetLimit,
      pendingSyncCount: pendingCount,
    );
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
  }) =>
      BudgetData(
        expenses: expenses ?? this.expenses,
        goals: goals ?? this.goals,
        budgetEntries: budgetEntries ?? this.budgetEntries,
        monthlyBudgetLimit: monthlyBudgetLimit ?? this.monthlyBudgetLimit,
        pendingSyncCount: pendingSyncCount ?? this.pendingSyncCount,
      );

  double get totalExpenses => expenses.fold(0, (sum, e) => sum + e.amount);

  double get totalAllocated =>
      budgetEntries.fold(0, (sum, e) => sum + e.allocatedAmount);

  double get budgetUsage => totalAllocated == 0 ? 0 : totalExpenses / totalAllocated;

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
