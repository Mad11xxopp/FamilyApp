import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../models/budget_entry.dart';
import '../models/expense.dart';
import '../services/budget_service.dart';
import '../services/role_service.dart';
import '../l10n/app_localizations.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/service_scope.dart';
import 'add_edit_budget_entry_screen.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  BudgetService get _budgetService => ServiceScope.of(context).budgetService;
  RoleService get _roleService => ServiceScope.of(context).roles;

  // ── Permission helpers ─────────────────────────────────────────────────────
  bool get _canView => _roleService.can(Permission.viewBudget);
  bool get _canAdd => _roleService.can(Permission.addBudget);
  bool get _canEdit => _roleService.can(Permission.editBudget);
  FamilyRole? get _currentRole => _roleService.currentRole;

  BudgetData? _data;
  bool _loading = true;
  String? _error;
  String? _selectedCategoryFilter;

  // ── Filtering & search ─────────────────────────────────────────────────────
  String _searchQuery = '';
  int? _selectedMonth;
  int? _selectedYear;
  bool _isSearching = false;
  final _searchController = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_data == null) _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!_canView) {
      if (mounted) {
        setState(() {
          _data = null;
          _loading = false;
          _error = null;
        });
      }
      return;
    }

    if (_data == null) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final data = await _budgetService.loadAll();
      if (mounted) {
        setState(() {
          _data = data;
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        if (_data != null) {
          final l = AppLocalizations.of(context)!;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l.refreshFailed(e.toString())),
              backgroundColor: Colors.orange,
            ),
          );
          setState(() {
            _loading = false;
          });
        } else {
          setState(() {
            _error = e.toString();
            _loading = false;
          });
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // CRUD helpers
  // ---------------------------------------------------------------------------

  Future<void> _openAddScreen() async {
    final result = await Navigator.push<BudgetEntry>(
      context,
      MaterialPageRoute(builder: (_) => const AddEditBudgetEntryScreen()),
    );
    if (result == null) return;

    final newExpense = Expense(
      name: result.title,
      category: result.category,
      amount: result.allocatedAmount,
      date: result.date,
      syncStatus: 'pending',
    );

    if (_data != null) {
      setState(() {
        _data = _data!.copyWith(
          expenses: [newExpense, ..._data!.expenses],
          pendingSyncCount: _data!.pendingSyncCount + 1,
        );
      });
    }

    await _budgetService.addExpense(newExpense);
    _loadData();
  }

  Future<void> _openEditScreen(Expense expense) async {
    final entryForEdit = BudgetEntry(
      id: expense.id,
      title: expense.name,
      category: expense.category,
      allocatedAmount: expense.amount,
      date: expense.date,
    );

    final result = await Navigator.push<BudgetEntry>(
      context,
      MaterialPageRoute(
        builder: (_) => AddEditBudgetEntryScreen(entry: entryForEdit),
      ),
    );
    if (result == null) return;

    final updated = expense.copyWith(
      name: result.title,
      category: result.category,
      amount: result.allocatedAmount,
      date: result.date,
      syncStatus: 'pending',
    );

    if (_data != null) {
      final updatedList =
          _data!.expenses.map((e) {
            return e.id == expense.id ? updated : e;
          }).toList();
      setState(() {
        _data = _data!.copyWith(
          expenses: updatedList,
          pendingSyncCount: _data!.pendingSyncCount + 1,
        );
      });
    }

    await _budgetService.updateExpense(updated);
    _loadData();
  }

  Future<void> _deleteExpense(Expense expense) async {
    if (expense.id == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) {
        final l = AppLocalizations.of(context)!;
        return AlertDialog(
          title: Text(l.deleteExpense),
          content: Text(l.deleteExpenseConfirm(expense.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.delete),
            ),
          ],
        );
      },
    );
    if (confirm != true) return;

    if (_data != null) {
      setState(() {
        _data = _data!.copyWith(
          expenses: _data!.expenses.where((e) => e.id != expense.id).toList(),
          pendingSyncCount: _data!.pendingSyncCount + 1,
        );
      });
    }

    await _budgetService.deleteExpense(expense.id!);
    _loadData();
  }

  // ---------------------------------------------------------------------------
  // Monthly budget limit dialog
  // ---------------------------------------------------------------------------

  void _showSetLimitDialog() {
    final ctrl = TextEditingController(
      text: _budgetService.monthlyBudgetLimit.toStringAsFixed(0),
    );
    final l = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(l.setMonthlyBudgetLimit),
            content: TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: l.limitLabel,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.account_balance_wallet),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l.cancel),
              ),
              ElevatedButton(
                onPressed: () {
                  final value = double.tryParse(ctrl.text.trim());
                  if (value != null && value > 0) {
                    _budgetService.monthlyBudgetLimit = value;
                    Navigator.pop(ctx);
                    _loadData();
                  }
                },
                child: Text(l.save),
              ),
            ],
          ),
    );
  }

  // ---------------------------------------------------------------------------
  // Filtered expenses helper
  // ---------------------------------------------------------------------------

  List<Expense> _filteredExpenses(BudgetData data) {
    var list = data.expenses;
    if (_selectedCategoryFilter != null) {
      list = list.where((e) => e.category == _selectedCategoryFilter).toList();
    }
    if (_selectedMonth != null) {
      final year = _selectedYear ?? DateTime.now().year;
      list =
          list
              .where(
                (e) => e.date.month == _selectedMonth && e.date.year == year,
              )
              .toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((e) => e.name.toLowerCase().contains(q)).toList();
    }
    return list;
  }

  // ---------------------------------------------------------------------------
  // AppBar
  // ---------------------------------------------------------------------------

  PreferredSizeWidget _buildAppBar() {
    if (_isSearching) {
      return AppBar(
        backgroundColor: Colors.teal,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed:
              () => setState(() {
                _isSearching = false;
                _searchQuery = '';
                _searchController.clear();
              }),
        ),
        title: TextField(
          controller: _searchController,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Search…',
            hintStyle: TextStyle(color: Colors.white54),
            border: InputBorder.none,
          ),
          onChanged: (v) => setState(() => _searchQuery = v),
        ),
        actions: [
          if (_searchController.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed:
                  () => setState(() {
                    _searchQuery = '';
                    _searchController.clear();
                  }),
            ),
        ],
      );
    }
    return AppBar(
      title: Text(AppLocalizations.of(context)!.budget),
      backgroundColor: Colors.teal,
      foregroundColor: Colors.white,
      actions: [
        if (_data != null && _data!.pendingSyncCount > 0)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Center(
              child: Badge(
                label: Text('${_data!.pendingSyncCount}'),
                child: const Icon(Icons.sync, size: 22),
              ),
            ),
          ),
        IconButton(
          icon: const Icon(Icons.search),
          tooltip: 'Search expenses',
          onPressed: () => setState(() => _isSearching = true),
        ),
        const GlobalAppBarActions(color: Colors.white),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Sync banner
  // ---------------------------------------------------------------------------

  Widget _buildSyncBanner(BudgetData data) {
    return Card(
      color: Colors.amber[700],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            const Icon(Icons.cloud_off, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                AppLocalizations.of(
                  context,
                )!.changesPendingSync(data.pendingSyncCount),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Icon(Icons.sync, color: Colors.white70, size: 18),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Monthly Budget Limit card
  // ---------------------------------------------------------------------------

  Widget _buildMonthlyLimitCard(BudgetData data) {
    final l = AppLocalizations.of(context)!;
    final limit = data.monthlyBudgetLimit;
    final spent = data.currentMonthTotal;
    final remaining = data.monthlyRemaining;
    final isOver = data.isOverBudget;
    final usage = data.monthlyUsageRatio;
    final monthName = _monthLabel(DateTime.now().month);

    final cardColor = isOver ? Colors.red[700]! : Colors.blueGrey[700]!;
    final barColor =
        isOver
            ? Colors.redAccent
            : usage > 0.8
            ? Colors.orangeAccent
            : Colors.white;

    return _buildCard(
      title: '$monthName ${l.budget}',
      color: cardColor,
      icon: Icons.account_balance_wallet,
      onTap: _canEdit ? _showSetLimitDialog : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _limitRow(l.monthlyLimit, limit),
          _limitRow(l.spentThisMonth, spent),
          _limitRow(
            isOver ? l.overBudgetBy : l.remaining,
            isOver ? remaining.abs() : remaining,
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: usage.clamp(0.0, 1.0),
              minHeight: 10,
              color: barColor,
              backgroundColor: Colors.white24,
            ),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              l.percentUsed(((usage * 100).toStringAsFixed(0))),
              style: TextStyle(
                color: isOver ? Colors.amberAccent : Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (isOver) ...[
            const SizedBox(height: 8),
            _warningBanner(
              icon: Icons.warning_amber_rounded,
              text: l.exceededBudgetLimit,
              color: Colors.amberAccent,
            ),
          ] else if (usage > 0.8) ...[
            const SizedBox(height: 8),
            _warningBanner(
              icon: Icons.info_outline,
              text: l.approachingBudgetLimit,
              color: Colors.orangeAccent,
            ),
          ],
          const SizedBox(height: 4),
          if (_canEdit)
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                l.tapToChangeLimit,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 11,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _warningBanner({
    required IconData icon,
    required String text,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _limitRow(String label, double value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70)),
          Text(
            '${value.toStringAsFixed(0)} ₸',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Reusable card
  // ---------------------------------------------------------------------------

  Widget _buildCard({
    required String title,
    required Color color,
    required IconData icon,
    required Widget child,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        color: color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 8,
        margin: const EdgeInsets.symmetric(vertical: 10),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: Colors.white, size: 28),
                  const SizedBox(width: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              child,
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Month filter row
  // ---------------------------------------------------------------------------

  Widget _buildMonthFilterRow(BudgetData data) {
    final allYears = <int>{};
    for (final e in data.expenses) {
      allYears.add(e.date.year);
    }
    final sortedYears = allYears.toList()..sort();

    return Card(
      color: Colors.teal[50],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.filter_list, size: 18, color: Colors.teal),
                const SizedBox(width: 6),
                const Text(
                  'Filter',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Colors.teal,
                  ),
                ),
                const Spacer(),
                if (_selectedMonth != null ||
                    _selectedYear != null ||
                    _selectedCategoryFilter != null ||
                    _searchQuery.isNotEmpty)
                  TextButton.icon(
                    onPressed:
                        () => setState(() {
                          _selectedMonth = null;
                          _selectedYear = null;
                          _selectedCategoryFilter = null;
                          _searchQuery = '';
                          _searchController.clear();
                          _isSearching = false;
                        }),
                    icon: const Icon(Icons.clear_all, size: 18),
                    label: Text(AppLocalizations.of(context)!.clearAll),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.teal,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (sortedYears.length > 1) ...[
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      key: ValueKey('year-$_selectedYear'),
                      initialValue: _selectedYear,
                      isDense: true,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Year',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('All years'),
                        ),
                        ...sortedYears.map(
                          (y) => DropdownMenuItem<int?>(
                            value: y,
                            child: Text('$y'),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _selectedYear = v),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    key: ValueKey('month-$_selectedMonth'),
                    initialValue: _selectedMonth,
                    isDense: true,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Month',
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('All months'),
                      ),
                      for (int m = 1; m <= 12; m++)
                        DropdownMenuItem<int?>(
                          value: m,
                          child: Text(_monthLabel(m)),
                        ),
                    ],
                    onChanged: (v) => setState(() => _selectedMonth = v),
                  ),
                ),
              ],
            ),
            if (_searchQuery.isNotEmpty) ...[
              const SizedBox(height: 8),
              Chip(
                label: Text('Search: "$_searchQuery"'),
                deleteIcon: const Icon(Icons.close, size: 16),
                onDeleted:
                    () => setState(() {
                      _searchQuery = '';
                      _searchController.clear();
                    }),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Categories card
  // ---------------------------------------------------------------------------

  Widget _buildCategoriesCard(BudgetData data) {
    final l = AppLocalizations.of(context)!;
    final categories = ['All', ...BudgetService.defaultCategories];
    return _buildCard(
      title: l.categories,
      color: Colors.teal,
      icon: Icons.category,
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children:
            categories.map((c) {
              final isAll = c == 'All';
              final isSelected =
                  (isAll && _selectedCategoryFilter == null) ||
                  (!isAll && _selectedCategoryFilter == c);
              final count =
                  isAll
                      ? data.expenses.length
                      : data.expenses.where((e) => e.category == c).length;
              return ChoiceChip(
                label: Text(
                  '$c ($count)',
                  style: TextStyle(
                    color: isSelected ? Colors.teal[900] : Colors.white,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                selected: isSelected,
                selectedColor: Colors.white,
                backgroundColor: Colors.teal[700],
                onSelected:
                    (_) => setState(
                      () => _selectedCategoryFilter = isAll ? null : c,
                    ),
              );
            }).toList(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Expenses card
  // ---------------------------------------------------------------------------

  Widget _buildExpensesCard(BudgetData data) {
    final l = AppLocalizations.of(context)!;
    final filtered = _filteredExpenses(data);
    final grouped = <String, List<Expense>>{};
    for (final e in filtered) {
      grouped.putIfAbsent(e.category, () => []).add(e);
    }

    return _buildCard(
      title: l.expenses,
      color: Colors.orange,
      icon: Icons.attach_money,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                l.noExpensesMatch,
                style: const TextStyle(color: Colors.white70),
              ),
            )
          else
            ...grouped.entries.map(
              (entry) => _buildCategoryGroup(
                category: entry.key,
                items: entry.value,
                subtotal: entry.value.fold<double>(
                  0,
                  (sum, e) => sum + e.amount,
                ),
              ),
            ),
          const Divider(color: Colors.white24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l.totalItems(filtered.length),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '${filtered.fold<double>(0, (s, e) => s + e.amount).toStringAsFixed(0)} ₸',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryGroup({
    required String category,
    required List<Expense> items,
    required double subtotal,
  }) {
    final categoryColors = <String, Color>{
      'Food': Colors.orange[800]!,
      'Transport': Colors.blue[700]!,
      'Entertainment': Colors.pink[400]!,
      'Education': Colors.deepPurple[400]!,
      'Medical': Colors.red[400]!,
    };
    final accent = categoryColors[category] ?? Colors.orange[700]!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 8, bottom: 4),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                category,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              Text(
                '${subtotal.toStringAsFixed(0)} ₸',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        ...items.map(
          (e) =>
              _canEdit
                  ? Dismissible(
                    key: ValueKey(e.id ?? e.hashCode),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 16),
                      color: Colors.red,
                      child: const Icon(Icons.delete, color: Colors.white),
                    ),
                    confirmDismiss: (_) async {
                      await _deleteExpense(e);
                      return false;
                    },
                    child: _buildExpenseTile(e),
                  )
                  : _buildExpenseTile(e),
        ),
      ],
    );
  }

  Widget _buildExpenseTile(Expense e) {
    return ListTile(
      dense: true,
      title: Row(
        children: [
          Expanded(
            child: Text(e.name, style: const TextStyle(color: Colors.white)),
          ),
          if (e.isPending)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Icon(Icons.sync, color: Colors.white38, size: 14),
            ),
        ],
      ),
      subtitle: Text(
        '${e.date.year}-${e.date.month.toString().padLeft(2, '0')}-${e.date.day.toString().padLeft(2, '0')}  –  ${e.amount.toStringAsFixed(0)} ₸',
        style: const TextStyle(color: Colors.white70, fontSize: 12),
      ),
      trailing:
          _canEdit
              ? IconButton(
                icon: const Icon(Icons.edit, color: Colors.white70, size: 20),
                onPressed: () => _openEditScreen(e),
              )
              : null,
    );
  }

  // ---------------------------------------------------------------------------
  // Budget Plans card
  // ---------------------------------------------------------------------------

  Widget _buildBudgetPlansCard(BudgetData data) {
    final l = AppLocalizations.of(context)!;
    return _buildCard(
      title: l.budgetPlans,
      color: Colors.purple,
      icon: Icons.calendar_today,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (data.budgetEntries.isEmpty)
            Text(
              l.noBudgetPlansYet,
              style: const TextStyle(color: Colors.white70),
            )
          else
            ...data.budgetEntries.map((b) => _buildBudgetEntryRow(b, data)),
          const Divider(color: Colors.white24),
          Text(
            l.monthlyTotal(data.totalAllocated.toStringAsFixed(0)),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          _buildUsageBar(data),
        ],
      ),
    );
  }

  Widget _buildBudgetEntryRow(BudgetEntry entry, BudgetData data) {
    final spent = data.expensesByCategory[entry.category] ?? 0;
    final pct = entry.allocatedAmount > 0 ? spent / entry.allocatedAmount : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  entry.title.isNotEmpty ? entry.title : entry.category,
                  style: const TextStyle(color: Colors.white),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${spent.toStringAsFixed(0)} / ${entry.allocatedAmount.toStringAsFixed(0)} ₸',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct.clamp(0.0, 1.0),
              minHeight: 6,
              color: pct > 1.0 ? Colors.redAccent : Colors.white,
              backgroundColor: Colors.purple[300],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUsageBar(BudgetData data) {
    final usage = data.budgetUsage;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: usage.clamp(0.0, 1.0),
              minHeight: 8,
              color: usage > 1.0 ? Colors.redAccent : Colors.white,
              backgroundColor: Colors.purple[300],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${(usage * 100).toStringAsFixed(0)}%',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Summary & Analytics card
  // ---------------------------------------------------------------------------

  Widget _buildSummaryCard(BudgetData data) {
    final l = AppLocalizations.of(context)!;
    final catMap = data.expensesByCategory;
    final monthlyCatMap = data.currentMonthByCategory;
    final highest = data.highestCategory;
    final highestMonthly = data.highestMonthlyCategory;
    final monthName = _monthLabel(DateTime.now().month);

    return _buildCard(
      title: l.summaryAnalytics,
      color: Colors.indigo,
      icon: Icons.analytics,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _summaryRow(l.totalExpensesAllTime, data.totalExpenses),
          _summaryRow(l.totalAllocatedBudget, data.totalAllocated),
          const Divider(color: Colors.white24, height: 20),
          Text(
            l.monthSpending(monthName),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          if (monthlyCatMap.isEmpty)
            Text(
              l.noExpensesThisMonth,
              style: const TextStyle(color: Colors.white70),
            )
          else
            ..._buildCategoryBars(
              monthlyCatMap,
              highlightCategory: highestMonthly?.key,
            ),
          _summaryRow(l.monthTotal, data.currentMonthTotal),
          const Divider(color: Colors.white24, height: 20),
          Text(
            l.allTimeByCategory,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          if (catMap.isEmpty)
            Text(l.noExpensesYet, style: const TextStyle(color: Colors.white70))
          else
            ..._buildCategoryBars(catMap, highlightCategory: highest?.key),
          if (highest != null) ...[
            const SizedBox(height: 8),
            _warningBanner(
              icon: Icons.trending_up,
              text: l.highestCategory(
                highest.key,
                highest.value.toStringAsFixed(0),
              ),
              color: Colors.amberAccent,
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryRow(String label, double value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70)),
          Text(
            '${value.toStringAsFixed(0)} ₸',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildCategoryBars(
    Map<String, double> catMap, {
    String? highlightCategory,
  }) {
    final maxVal = catMap.values.fold<double>(0, (a, b) => a > b ? a : b);
    return catMap.entries.map((entry) {
      final ratio = maxVal > 0 ? entry.value / maxVal : 0.0;
      final isHighest = entry.key == highlightCategory;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  entry.key,
                  style: TextStyle(
                    color: isHighest ? Colors.amberAccent : Colors.white,
                    fontWeight: isHighest ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                Text(
                  '${entry.value.toStringAsFixed(0)} ₸',
                  style: TextStyle(
                    color: isHighest ? Colors.amberAccent : Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio.clamp(0.0, 1.0),
                minHeight: 6,
                color: isHighest ? Colors.amberAccent : Colors.white,
                backgroundColor: Colors.indigo[300],
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // Goals card
  // ---------------------------------------------------------------------------

  Widget _buildGoalsCard(BudgetData data) {
    final l = AppLocalizations.of(context)!;
    return _buildCard(
      title: l.savingsGoals,
      color: Colors.green,
      icon: Icons.savings,
      child:
          data.goals.isEmpty
              ? Text(
                l.noGoalsYet,
                style: const TextStyle(color: Colors.white70),
              )
              : Column(
                children:
                    data.goals
                        .map(
                          (g) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    g.name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '${g.saved.toStringAsFixed(0)} / ${g.target.toStringAsFixed(0)} ₸',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: (g.saved / g.target).clamp(0.0, 1.0),
                                  minHeight: 10,
                                  color: Colors.white,
                                  backgroundColor: Colors.green[300],
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                          ),
                        )
                        .toList(),
              ),
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  static String _monthLabel(int month) {
    const months = [
      '',
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return months[month];
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (!_canView) {
      return Scaffold(
        appBar: AppBar(
          title: Text(AppLocalizations.of(context)!.budget),
          backgroundColor: Colors.teal,
        ),
        body: _BudgetAccessDenied(role: _currentRole),
      );
    }

    return Scaffold(
      appBar: _buildAppBar(),
      floatingActionButton:
          _canAdd
              ? FloatingActionButton(
                onPressed: _openAddScreen,
                child: const Icon(Icons.add),
              )
              : null,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            Text(
              AppLocalizations.of(context)!.failedToLoadBudget,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadData,
              child: Text(AppLocalizations.of(context)!.retry),
            ),
          ],
        ),
      );
    }

    final data = _data!;
    final hasPending = data.pendingSyncCount > 0;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            _buildRoleBanner(),
            if (hasPending) _buildSyncBanner(data),
            _buildMonthlyLimitCard(data),
            _buildSummaryCard(data),
            _buildMonthFilterRow(data),
            _buildCategoriesCard(data),
            _buildExpensesCard(data),
            _buildBudgetPlansCard(data),
            _buildGoalsCard(data),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Role banner
  // ---------------------------------------------------------------------------

  Widget _buildRoleBanner() {
    final role = _currentRole;
    if (role == null) return const SizedBox.shrink();

    final label = roleLabels[role] ?? role.name;
    final isReadOnly = !_canAdd && !_canEdit;

    final Color bgColor;
    final IconData icon;
    switch (role) {
      case FamilyRole.familyAdmin:
        bgColor = Colors.deepPurple;
        icon = Icons.admin_panel_settings;
      case FamilyRole.parent:
        bgColor = Colors.teal[700]!;
        icon = Icons.supervisor_account;
      case FamilyRole.caregiver:
        bgColor = Colors.blue[600]!;
        icon = Icons.volunteer_activism;
      case FamilyRole.child:
        bgColor = Colors.orange[700]!;
        icon = Icons.child_care;
      case FamilyRole.doctor:
        bgColor = Colors.red[700]!;
        icon = Icons.medical_services;
    }

    return Card(
      color: bgColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    isReadOnly
                        ? AppLocalizations.of(context)!.readOnlyAccess
                        : _canEdit
                        ? AppLocalizations.of(context)!.fullAccess
                        : AppLocalizations.of(context)!.viewAndAddExpenses,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (isReadOnly)
              const Icon(Icons.lock_outline, color: Colors.white54, size: 18),
          ],
        ),
      ),
    );
  }
}

class _BudgetAccessDenied extends StatelessWidget {
  final FamilyRole? role;

  const _BudgetAccessDenied({required this.role});

  @override
  Widget build(BuildContext context) {
    final label = role == null ? 'guest' : (roleLabels[role] ?? role!.name);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: Colors.teal.withValues(alpha: 0.12),
              child: const Icon(
                Icons.lock_outline,
                color: Colors.teal,
                size: 34,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Семейный бюджет защищен',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Роль "$label" не видит общий бюджет семьи. Для детей доступны задачи и личные карманные деньги.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[700], height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}
