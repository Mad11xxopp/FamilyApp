import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/allowance.dart';
import '../models/expense.dart';
import '../models/family_finance.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/service_scope.dart';
import 'allowance_screen.dart';

typedef _ExpenseDialogResult = ({String title, String category, double amount});
typedef _WhatIfDialogResult = ({double amount, int children});

class MoneyHubScreen extends StatefulWidget {
  const MoneyHubScreen({super.key});

  @override
  State<MoneyHubScreen> createState() => _MoneyHubScreenState();
}

double _safeProgress(double value) {
  if (!value.isFinite) return 0;
  return value.clamp(0.0, 1.0).toDouble();
}

class _MoneyHubScreenState extends State<MoneyHubScreen> {
  FamilyFinanceSummary? _finance;
  AllowanceWhatIfResult? _whatIf;
  List<Allowance> _allowances = const [];
  bool _loaded = false;
  bool _loading = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final locator = ServiceScope.read(context);
      final roles = locator.roles;
      final finance =
          roles.can(Permission.viewBudget) ||
                  roles.can(Permission.viewAllowance)
              ? await locator.familyFinanceService.loadSummary()
              : null;
      final allowances =
          roles.can(Permission.viewAllowance)
              ? finance?.allowances ?? <Allowance>[]
              : <Allowance>[];

      if (!mounted) return;
      setState(() {
        _finance = finance;
        _allowances = allowances;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Не удалось обновить финансовые данные.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roles = ServiceScope.of(context).roles;
    final canBudget = roles.can(Permission.viewBudget);
    final canAllowance = roles.can(Permission.viewAllowance);
    final canManageFinance =
        roles.can(Permission.addBudget) || roles.can(Permission.editBudget);
    final hasMoneyAccess = canBudget || canAllowance;
    final actions = [
      if (canAllowance)
        _HubAction(
          icon: Icons.savings_outlined,
          title: 'Карманные',
          subtitle: 'Баланс, награды и контроль',
          value: _money(_totalAllowanceBalance),
          color: Colors.teal,
          screen: const AllowanceScreen(),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Деньги'),
        actions: const [GlobalAppBarActions()],
      ),
      body:
          !hasMoneyAccess
              ? const _EmptyMoneyState()
              : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    if (canBudget)
                      _FamilyBalanceCard(
                        finance: _finance,
                        loading: _loading,
                        canManage: canManageFinance,
                        onSetBudget: () => _openBalanceDialog(setBudget: true),
                        onAddMoney: () => _openBalanceDialog(setBudget: false),
                        onDecrease: _openDecreaseBalanceDialog,
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      _InlineNotice(message: _error!),
                    ],
                    if (_finance != null && canBudget) ...[
                      const SizedBox(height: 16),
                      _BudgetForecastCard(forecast: _finance!.forecast),
                      const SizedBox(height: 16),
                      _BudgetComparisonCard(finance: _finance!),
                      const SizedBox(height: 16),
                      _ExpenseCategoriesCard(
                        finance: _finance!,
                        canManage: canManageFinance,
                        onAddExpense: _openExpenseDialog,
                      ),
                      const SizedBox(height: 16),
                      _AllowanceCalculatorCard(
                        result: _whatIf,
                        onCalculate: _openWhatIfDialog,
                      ),
                      const SizedBox(height: 16),
                      _ChildLimitsCard(
                        limits: _finance!.childLimits,
                        canManage: canManageFinance,
                        onSetLimit: _openChildLimitDialog,
                      ),
                      if (_finance!.pendingChoreRewards.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _PendingRewardsCard(
                          rewards: _finance!.pendingChoreRewards,
                          canManage: canManageFinance,
                          onApprove: _approveChoreReward,
                        ),
                      ],
                      const SizedBox(height: 16),
                      _RecentBalanceTransactionsCard(
                        transactions: _finance!.balanceHistory,
                      ),
                    ],
                    if (_finance != null && canAllowance && !canBudget) ...[
                      _AllowanceOnlyCard(
                        allowances: _finance!.allowances,
                        limits: _finance!.childLimits,
                      ),
                    ],
                    if (actions.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      const _SectionHeader(title: 'Быстрые действия'),
                      const SizedBox(height: 10),
                      _ActionGrid(actions: actions),
                    ],
                  ],
                ),
              ),
    );
  }

  Future<double?> _amountDialog({
    required String title,
    required String label,
    bool allowZero = false,
  }) async {
    final value = await showDialog<double>(
      context: context,
      builder: (context) => _AmountInputDialog(title: title, label: label),
    );
    if (value == null) return null;
    if (!value.isFinite || value < 0 || (!allowZero && value == 0)) {
      _showSnack(
        allowZero
            ? 'Amount cannot be negative.'
            : 'Amount must be greater than zero.',
      );
      return null;
    }
    return value;
  }

  Future<void> _openBalanceDialog({required bool setBudget}) async {
    final amount = await _amountDialog(
      title: setBudget ? 'Add budget' : 'Add family money',
      label: setBudget ? 'Family balance' : 'Amount to add',
      allowZero: setBudget,
    );
    if (amount == null || !mounted) return;
    try {
      final service = ServiceScope.read(context).familyFinanceService;
      final currentBalance = _finance?.currentBalance ?? 0;
      if (setBudget) {
        await service.setBalance(amount);
        _applyLocalBalanceUpdate(
          nextAmount: amount,
          delta: amount - currentBalance,
          type: 'set',
          description: 'Family budget set',
        );
      } else {
        await service.increaseBalance(amount);
        _applyLocalBalanceUpdate(
          nextAmount: currentBalance + amount,
          delta: amount,
          type: 'increase',
          description: 'Family money added',
        );
      }
    } catch (e) {
      _showSnack(e.toString());
    }
  }

  Future<void> _openDecreaseBalanceDialog() async {
    final amount = await _amountDialog(
      title: 'Decrease family money',
      label: 'Amount to subtract',
    );
    if (amount == null || !mounted) return;
    try {
      await ServiceScope.read(
        context,
      ).familyFinanceService.decreaseBalance(amount);
      _applyLocalBalanceUpdate(
        nextAmount: (_finance?.currentBalance ?? 0) - amount,
        delta: -amount,
        type: 'decrease',
        description: 'Family money decreased',
      );
    } catch (e) {
      _showSnack(e.toString());
    }
  }

  Future<void> _openExpenseDialog() async {
    final result = await showDialog<_ExpenseDialogResult>(
      context: context,
      builder: (context) => const _ExpenseInputDialog(),
    );
    if (result == null || !mounted) return;
    try {
      await ServiceScope.read(context).familyFinanceService.addExpense(
        title: result.title,
        category: result.category,
        amount: result.amount,
      );
      _applyLocalExpense(result);
    } catch (e) {
      _showSnack(e.toString());
    }
  }

  Future<void> _openWhatIfDialog() async {
    final result = await showDialog<_WhatIfDialogResult>(
      context: context,
      builder:
          (context) => _WhatIfInputDialog(
            initialChildCount:
                _finance?.childLimits.length ?? _allowances.length,
          ),
    );
    if (result == null || !mounted) return;
    try {
      final calculation = await ServiceScope.read(
        context,
      ).familyFinanceService.calculateAllowance(
        amountPerChild: result.amount,
        childCount: result.children,
      );
      setState(() => _whatIf = calculation);
    } catch (e) {
      _showSnack(e.toString());
    }
  }

  Future<void> _openChildLimitDialog(ChildLimitStatus limit) async {
    final amount = await _amountDialog(
      title: 'Set child limit',
      label: '${limit.childName} monthly limit',
      allowZero: true,
    );
    if (amount == null || !mounted) return;
    try {
      await ServiceScope.read(context).familyFinanceService.setChildLimit(
        childId: limit.childId,
        monthlyLimit: amount,
      );
      _applyLocalChildLimit(limit, amount);
    } catch (e) {
      _showSnack(e.toString());
    }
  }

  Future<void> _approveChoreReward(PendingChoreReward reward) async {
    try {
      await ServiceScope.read(
        context,
      ).familyFinanceService.approveChoreReward(reward.chore.id);
      await _load();
      _showSnack('Allowance payment approved.');
    } catch (e) {
      _showSnack(e.toString());
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _applyLocalBalanceUpdate({
    required double nextAmount,
    required double delta,
    required String type,
    required String description,
  }) {
    if (!mounted) return;
    final now = DateTime.now();
    final old = _finance;
    final previousForecast = old?.forecast;
    final forecast = _forecastForBalance(
      currentBalance: nextAmount,
      previous: previousForecast,
    );
    final familyId =
        old?.balance?.familyId ??
        ServiceScope.read(context).roles.currentMember?.familyId ??
        0;
    final balance = FamilyBalance(
      id: old?.balance?.id,
      familyId: familyId,
      amount: nextAmount,
      currency: old?.balance?.currency ?? 'KZT',
      createdAt: old?.balance?.createdAt ?? now,
      updatedAt: now,
    );
    final transaction = BalanceTransaction(
      familyId: familyId,
      type: type,
      amount: delta,
      balanceAfter: nextAmount,
      description: description,
      createdAt: now,
    );

    setState(() {
      _error = null;
      _loading = false;
      _finance = FamilyFinanceSummary(
        balance: balance,
        expenses: old?.expenses ?? const [],
        allowances: old?.allowances ?? const [],
        balanceHistory: [transaction, ...?old?.balanceHistory],
        childLimits: old?.childLimits ?? const [],
        pendingChoreRewards: old?.pendingChoreRewards ?? const [],
        forecast: forecast,
      );
      _allowances = _finance?.allowances ?? const [];
    });
  }

  void _applyLocalExpense(
    ({String title, String category, double amount}) result,
  ) {
    if (!mounted) return;
    final old = _finance;
    if (old == null) return;
    final familyId =
        old.balance?.familyId ??
        ServiceScope.read(context).roles.currentMember?.familyId;
    final normalizedCategory =
        financeExpenseCategories.contains(result.category)
            ? result.category
            : 'other';
    final expense = Expense(
      name:
          result.title.trim().isEmpty
              ? normalizedCategory
              : result.title.trim(),
      category: normalizedCategory,
      amount: result.amount,
      familyId: familyId,
      syncStatus: 'pending',
    );
    final nextExpenses = [expense, ...old.expenses];
    final oldExpensePlan = _plannedExpensesFrom(old.expenses);
    final budgetEntryPlan = (old.forecast.plannedExpenses - oldExpensePlan)
        .clamp(0.0, double.infinity);
    final forecast = _forecastForBalance(
      currentBalance: old.currentBalance,
      previous: old.forecast,
      plannedExpenses: budgetEntryPlan + _plannedExpensesFrom(nextExpenses),
      recurringExpenses: _recurringExpensesFrom(nextExpenses),
    );

    setState(() {
      _error = null;
      _finance = FamilyFinanceSummary(
        balance: old.balance,
        expenses: nextExpenses,
        allowances: old.allowances,
        balanceHistory: old.balanceHistory,
        childLimits: old.childLimits,
        pendingChoreRewards: old.pendingChoreRewards,
        forecast: forecast,
      );
    });
  }

  void _applyLocalChildLimit(ChildLimitStatus limit, double monthlyLimit) {
    if (!mounted) return;
    final old = _finance;
    if (old == null) return;
    final updatedLimit = ChildLimitStatus(
      childId: limit.childId,
      childName: limit.childName,
      limit: monthlyLimit,
      used: limit.used,
    );
    final limits =
        old.childLimits
            .map((item) => item.childId == limit.childId ? updatedLimit : item)
            .toList();

    setState(() {
      _error = null;
      _finance = FamilyFinanceSummary(
        balance: old.balance,
        expenses: old.expenses,
        allowances: old.allowances,
        balanceHistory: old.balanceHistory,
        childLimits: limits,
        pendingChoreRewards: old.pendingChoreRewards,
        forecast: old.forecast,
      );
    });
  }

  BudgetForecast _forecastForBalance({
    required double currentBalance,
    BudgetForecast? previous,
    double? plannedExpenses,
    double? allowances,
    double? recurringExpenses,
  }) {
    final planned = plannedExpenses ?? previous?.plannedExpenses ?? 0;
    final allowanceProjection = allowances ?? previous?.allowances ?? 0;
    final recurring = recurringExpenses ?? previous?.recurringExpenses ?? 0;
    final projected =
        currentBalance - planned - allowanceProjection - recurring;
    final health =
        projected < 0
            ? BudgetHealth.notEnough
            : projected < currentBalance * 0.15
            ? BudgetHealth.risk
            : BudgetHealth.safe;
    return BudgetForecast(
      currentBalance: currentBalance,
      plannedExpenses: planned,
      allowances: allowanceProjection,
      recurringExpenses: recurring,
      projectedBalance: projected,
      health: health,
    );
  }

  double _plannedExpensesFrom(List<Expense> expenses) {
    return _currentMonthExpenses(expenses)
        .where((expense) => expense.category.toLowerCase() != 'other')
        .fold<double>(0, (sum, item) => sum + item.amount);
  }

  double _recurringExpensesFrom(List<Expense> expenses) {
    return _currentMonthExpenses(expenses)
        .where((expense) => expense.category.toLowerCase() == 'other')
        .fold<double>(0, (sum, item) => sum + item.amount);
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

  double get _totalAllowanceBalance =>
      _allowances.fold(0, (sum, item) => sum + item.currentBalance);
}

class _AmountInputDialog extends StatefulWidget {
  final String title;
  final String label;

  const _AmountInputDialog({required this.title, required this.label});

  @override
  State<_AmountInputDialog> createState() => _AmountInputDialogState();
}

class _AmountInputDialogState extends State<_AmountInputDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = double.tryParse(_controller.text.replaceAll(',', '.'));
    if (amount == null) {
      setState(() => _error = 'Enter a valid amount.');
      return;
    }
    Navigator.pop(context, amount);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: widget.label,
          suffixText: 'KZT',
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}

class _ExpenseInputDialog extends StatefulWidget {
  const _ExpenseInputDialog();

  @override
  State<_ExpenseInputDialog> createState() => _ExpenseInputDialogState();
}

class _ExpenseInputDialogState extends State<_ExpenseInputDialog> {
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  var _category = financeExpenseCategories.first;
  String? _amountError;

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = double.tryParse(_amountController.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      setState(() => _amountError = 'Enter an amount greater than zero.');
      return;
    }
    Navigator.pop(context, (
      title: _titleController.text.trim(),
      category: _category,
      amount: amount,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add expense'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _category,
            items:
                financeExpenseCategories
                    .map(
                      (item) =>
                          DropdownMenuItem(value: item, child: Text(item)),
                    )
                    .toList(),
            onChanged:
                (value) => setState(() => _category = value ?? _category),
            decoration: const InputDecoration(labelText: 'Category'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount',
              suffixText: 'KZT',
              errorText: _amountError,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Add')),
      ],
    );
  }
}

class _WhatIfInputDialog extends StatefulWidget {
  final int initialChildCount;

  const _WhatIfInputDialog({required this.initialChildCount});

  @override
  State<_WhatIfInputDialog> createState() => _WhatIfInputDialogState();
}

class _WhatIfInputDialogState extends State<_WhatIfInputDialog> {
  final _amountController = TextEditingController();
  late final TextEditingController _countController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _countController = TextEditingController(
      text: widget.initialChildCount.toString(),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _countController.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = double.tryParse(_amountController.text.replaceAll(',', '.'));
    final children = int.tryParse(_countController.text);
    if (amount == null || amount < 0 || children == null || children < 0) {
      setState(() => _error = 'Enter valid allowance and child count.');
      return;
    }
    Navigator.pop(context, (amount: amount, children: children));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Allowance what-if'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount per child',
              suffixText: 'KZT',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _countController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Number of children'),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Calculate')),
      ],
    );
  }
}

class _AllowanceOnlyCard extends StatelessWidget {
  final List<Allowance> allowances;
  final List<ChildLimitStatus> limits;

  const _AllowanceOnlyCard({required this.allowances, required this.limits});

  @override
  Widget build(BuildContext context) {
    final allowance = allowances.isEmpty ? null : allowances.first;
    final limit = limits.isEmpty ? null : limits.first;
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.savings_outlined, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'My allowance',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            allowance == null ? '--' : _money(allowance.currentBalance),
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          if (allowance == null)
            const Text('No allowance has been added yet.')
          else ...[
            _MiniRow('earned this month', allowance.monthEarned),
            _MiniRow('spent this month', allowance.monthSpent),
            if (limit != null) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: _safeProgress(limit.usageRatio),
                color: limit.isExceeded ? Colors.red : null,
              ),
              const SizedBox(height: 6),
              Text(
                limit.limit <= 0
                    ? 'No monthly limit set'
                    : 'Remaining limit: ${_money(limit.remaining)}',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _FamilyBalanceCard extends StatelessWidget {
  final FamilyFinanceSummary? finance;
  final bool loading;
  final bool canManage;
  final VoidCallback onSetBudget;
  final VoidCallback onAddMoney;
  final VoidCallback onDecrease;

  const _FamilyBalanceCard({
    required this.finance,
    required this.loading,
    required this.canManage,
    required this.onSetBudget,
    required this.onAddMoney,
    required this.onDecrease,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasBalance = finance?.hasBalance ?? false;
    final balance = finance?.currentBalance ?? 0;
    final projected = finance?.forecast.projectedBalance ?? 0;
    final usage =
        balance <= 0
            ? 0.0
            : ((balance - projected).clamp(0.0, balance) / balance);

    return Container(
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.wallet_outlined, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasBalance
                          ? 'Family balance'
                          : 'No family budget added yet',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      hasBalance
                          ? 'Manual budget, expenses and allowance planning'
                          : 'Add budget to start finance calculations',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onPrimaryContainer.withValues(
                          alpha: 0.72,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  hasBalance ? _money(balance) : '--',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                hasBalance
                    ? 'forecast ${_money(projected)}'
                    : 'waiting for budget',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: _safeProgress(usage),
              minHeight: 8,
              backgroundColor: scheme.surface.withValues(alpha: 0.72),
            ),
          ),
          if (loading) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(
              minHeight: 2,
              backgroundColor: scheme.surface.withValues(alpha: 0.35),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: canManage ? onSetBudget : null,
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: Text(hasBalance ? 'Edit budget' : 'Add budget'),
              ),
              OutlinedButton.icon(
                onPressed: canManage && hasBalance ? onAddMoney : null,
                icon: const Icon(Icons.add),
                label: const Text('Add family money'),
              ),
              OutlinedButton.icon(
                onPressed: canManage && hasBalance ? onDecrease : null,
                icon: const Icon(Icons.remove),
                label: const Text('Decrease'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BudgetForecastCard extends StatelessWidget {
  final BudgetForecast forecast;

  const _BudgetForecastCard({required this.forecast});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color =
        forecast.health == BudgetHealth.safe
            ? Colors.green
            : forecast.health == BudgetHealth.risk
            ? Colors.orange
            : scheme.error;
    final outgoing =
        forecast.plannedExpenses +
        forecast.allowances +
        forecast.recurringExpenses;
    final usage =
        forecast.currentBalance <= 0 ? 0.0 : outgoing / forecast.currentBalance;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  forecast.label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              Text(
                _money(forecast.projectedBalance),
                style: TextStyle(fontWeight: FontWeight.w800, color: color),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final ring = SizedBox(
                width: 112,
                height: 112,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size.square(112),
                      painter: _RingProgressPainter(
                        progress: _safeProgress(usage),
                        color: color,
                        backgroundColor: scheme.surfaceContainerHighest
                            .withValues(alpha: 0.8),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(_safeProgress(usage) * 100).round()}%',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                        Text(
                          'planned',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ],
                ),
              );
              final details = Column(
                children: [
                  _StackedBudgetBar(forecast: forecast, balanceColor: color),
                  const SizedBox(height: 12),
                  _BudgetBreakdownRow(
                    label: 'planned expenses',
                    value: forecast.plannedExpenses,
                    color: Colors.orange,
                    ratio:
                        forecast.currentBalance <= 0
                            ? 0
                            : forecast.plannedExpenses /
                                forecast.currentBalance,
                  ),
                  _BudgetBreakdownRow(
                    label: 'allowances',
                    value: forecast.allowances,
                    color: Colors.teal,
                    ratio:
                        forecast.currentBalance <= 0
                            ? 0
                            : forecast.allowances / forecast.currentBalance,
                  ),
                  _BudgetBreakdownRow(
                    label: 'recurring expenses',
                    value: forecast.recurringExpenses,
                    color: Colors.indigo,
                    ratio:
                        forecast.currentBalance <= 0
                            ? 0
                            : forecast.recurringExpenses /
                                forecast.currentBalance,
                  ),
                ],
              );

              if (constraints.maxWidth < 360) {
                return Column(
                  children: [ring, const SizedBox(height: 14), details],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ring,
                  const SizedBox(width: 16),
                  Expanded(child: details),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BudgetComparisonCard extends StatelessWidget {
  final FamilyFinanceSummary finance;

  const _BudgetComparisonCard({required this.finance});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final points = _buildPoints();
    final totalIncome = points.fold(0.0, (sum, item) => sum + item.income);
    final totalExpenses = points.fold(0.0, (sum, item) => sum + item.expenses);

    return _Panel(
      title: 'Comparison chart',
      icon: Icons.show_chart,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _LegendPill(
                color: Colors.green,
                label: 'Income',
                value: _money(totalIncome),
              ),
              _LegendPill(
                color: Colors.redAccent,
                label: 'Expenses',
                value: _money(totalExpenses),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 164,
            width: double.infinity,
            child: CustomPaint(
              painter: _ComparisonLineChartPainter(
                points: points,
                incomeColor: Colors.green,
                expenseColor: Colors.redAccent,
                gridColor: scheme.outlineVariant,
                textColor: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<_MonthComparisonPoint> _buildPoints() {
    final now = DateTime.now();
    final months = List.generate(
      6,
      (index) => DateTime(now.year, now.month - 5 + index),
    );
    final income = List<double>.filled(months.length, 0);
    final expenses = List<double>.filled(months.length, 0);

    for (final expense in finance.expenses) {
      final index = _monthIndex(expense.date, months);
      if (index != null) expenses[index] += expense.amount;
    }
    for (final transaction in finance.balanceHistory) {
      if (transaction.amount <= 0) continue;
      final index = _monthIndex(transaction.createdAt, months);
      if (index != null) income[index] += transaction.amount;
    }

    return List.generate(
      months.length,
      (index) => _MonthComparisonPoint(
        label: _monthLabel(months[index]),
        income: income[index],
        expenses: expenses[index],
      ),
    );
  }
}

class _ExpenseCategoriesCard extends StatelessWidget {
  final FamilyFinanceSummary finance;
  final bool canManage;
  final VoidCallback onAddExpense;

  const _ExpenseCategoriesCard({
    required this.finance,
    required this.canManage,
    required this.onAddExpense,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final totals = <String, double>{
      for (final c in financeExpenseCategories) c: 0,
    };
    for (final expense in finance.expenses) {
      totals[expense.category] =
          (totals[expense.category] ?? 0) + expense.amount;
    }
    final segments =
        financeExpenseCategories
            .map(
              (category) => _ChartSegment(
                label: _categoryLabel(category),
                value: totals[category] ?? 0,
                color: _categoryColor(category),
                icon: _categoryIcon(category),
              ),
            )
            .toList();
    final total = segments.fold(0.0, (sum, item) => sum + item.value);

    return _Panel(
      title: 'Expense categories',
      icon: Icons.category_outlined,
      trailing: TextButton.icon(
        onPressed: canManage ? onAddExpense : null,
        icon: const Icon(Icons.add),
        label: const Text('Expense'),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final chart = SizedBox(
            width: 132,
            height: 132,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size.square(132),
                  painter: _DonutChartPainter(
                    segments: segments,
                    backgroundColor: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.7,
                    ),
                  ),
                ),
                SizedBox(
                  width: 82,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _money(total),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w900),
                        ),
                      ),
                      Text(
                        'total',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
          final legend = Column(
            children:
                segments
                    .map(
                      (segment) =>
                          _CategoryBreakdownRow(segment: segment, total: total),
                    )
                    .toList(),
          );

          if (constraints.maxWidth < 360) {
            return Column(
              children: [chart, const SizedBox(height: 14), legend],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              chart,
              const SizedBox(width: 16),
              Expanded(child: legend),
            ],
          );
        },
      ),
    );
  }
}

class _AllowanceCalculatorCard extends StatelessWidget {
  final AllowanceWhatIfResult? result;
  final VoidCallback onCalculate;

  const _AllowanceCalculatorCard({
    required this.result,
    required this.onCalculate,
  });

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'What-if allowance',
      icon: Icons.calculate_outlined,
      trailing: TextButton(
        onPressed: onCalculate,
        child: const Text('Calculate'),
      ),
      child:
          result == null
              ? const Text('If I give each child X amount, can we afford it?')
              : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _MiniRow('total allowance cost', result!.totalAllowanceCost),
                  _MiniRow(
                    'remaining family balance',
                    result!.remainingFamilyBalance,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    result!.warningMessage,
                    style: TextStyle(
                      color: result!.canAfford ? Colors.green : Colors.red,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
    );
  }
}

class _ChildLimitsCard extends StatelessWidget {
  final List<ChildLimitStatus> limits;
  final bool canManage;
  final ValueChanged<ChildLimitStatus> onSetLimit;

  const _ChildLimitsCard({
    required this.limits,
    required this.canManage,
    required this.onSetLimit,
  });

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'Child spending limits',
      icon: Icons.lock_outline,
      child:
          limits.isEmpty
              ? const Text('No children in this family yet.')
              : Column(
                children:
                    limits
                        .map(
                          (limit) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(limit.childName),
                            subtitle: LinearProgressIndicator(
                              value: _safeProgress(limit.usageRatio),
                              color: limit.isExceeded ? Colors.red : null,
                            ),
                            trailing: TextButton(
                              onPressed:
                                  canManage ? () => onSetLimit(limit) : null,
                              child: Text(
                                limit.limit <= 0
                                    ? 'Set limit'
                                    : _money(limit.remaining),
                              ),
                            ),
                          ),
                        )
                        .toList(),
              ),
    );
  }
}

class _PendingRewardsCard extends StatelessWidget {
  final List<PendingChoreReward> rewards;
  final bool canManage;
  final ValueChanged<PendingChoreReward> onApprove;

  const _PendingRewardsCard({
    required this.rewards,
    required this.canManage,
    required this.onApprove,
  });

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'Chore rewards waiting approval',
      icon: Icons.task_alt,
      child: Column(
        children:
            rewards
                .map(
                  (reward) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(reward.chore.title),
                    subtitle: Text(reward.childName),
                    trailing: FilledButton(
                      onPressed: canManage ? () => onApprove(reward) : null,
                      child: Text(_money(reward.chore.rewardAmount)),
                    ),
                  ),
                )
                .toList(),
      ),
    );
  }
}

class _RecentBalanceTransactionsCard extends StatefulWidget {
  final List<BalanceTransaction> transactions;

  const _RecentBalanceTransactionsCard({required this.transactions});

  @override
  State<_RecentBalanceTransactionsCard> createState() =>
      _RecentBalanceTransactionsCardState();
}

class _RecentBalanceTransactionsCardState
    extends State<_RecentBalanceTransactionsCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final transactions = [...widget.transactions]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final visibleTransactions =
        _expanded ? transactions : transactions.take(3).toList();
    final canExpand = transactions.length > 3;

    return _Panel(
      title: 'Balance history',
      icon: Icons.history,
      child:
          transactions.isEmpty
              ? const Text('No balance history yet.')
              : Column(
                children: [
                  ...visibleTransactions.map(
                    (transaction) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(transaction.description ?? transaction.type),
                      subtitle: Text(
                        transaction.createdAt.toLocal().toString(),
                      ),
                      trailing: Text(
                        _money(transaction.amount),
                        style: TextStyle(
                          color:
                              transaction.amount >= 0
                                  ? Colors.green
                                  : Colors.red,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  if (canExpand)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () {
                          setState(() => _expanded = !_expanded);
                        },
                        icon: Icon(
                          _expanded ? Icons.expand_less : Icons.expand_more,
                        ),
                        label: Text(_expanded ? 'Скрыть' : 'Подробнее'),
                      ),
                    ),
                ],
              ),
    );
  }
}

class _Panel extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  const _Panel({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _MiniRow extends StatelessWidget {
  final String label;
  final double value;

  const _MiniRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            _money(value),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _StackedBudgetBar extends StatelessWidget {
  final BudgetForecast forecast;
  final Color balanceColor;

  const _StackedBudgetBar({required this.forecast, required this.balanceColor});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final remaining = math.max(0.0, forecast.projectedBalance);
    final outgoing =
        forecast.plannedExpenses +
        forecast.allowances +
        forecast.recurringExpenses;
    final parts =
        [
          _StackedBudgetPart(forecast.plannedExpenses, Colors.orange),
          _StackedBudgetPart(forecast.allowances, Colors.teal),
          _StackedBudgetPart(forecast.recurringExpenses, Colors.indigo),
          _StackedBudgetPart(remaining, balanceColor.withValues(alpha: 0.82)),
        ].where((part) => part.value > 0).toList();
    final total = parts.fold(0.0, (sum, part) => sum + part.value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Budget load',
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              _money(outgoing),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 12,
            child:
                total <= 0
                    ? ColoredBox(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.9,
                      ),
                    )
                    : Row(
                      children:
                          parts
                              .map(
                                (part) => Expanded(
                                  flex: math.max(
                                    1,
                                    (part.value / total * 1000).round(),
                                  ),
                                  child: ColoredBox(color: part.color),
                                ),
                              )
                              .toList(),
                    ),
          ),
        ),
      ],
    );
  }
}

class _BudgetBreakdownRow extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  final double ratio;

  const _BudgetBreakdownRow({
    required this.label,
    required this.value,
    required this.color,
    required this.ratio,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                _money(value),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: _safeProgress(ratio),
              minHeight: 5,
              color: color,
              backgroundColor: scheme.surfaceContainerHighest.withValues(
                alpha: 0.9,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendPill extends StatelessWidget {
  final Color color;
  final String label;
  final String value;

  const _LegendPill({
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(width: 6),
          Text(
            value,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBreakdownRow extends StatelessWidget {
  final _ChartSegment segment;
  final double total;

  const _CategoryBreakdownRow({required this.segment, required this.total});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ratio = total <= 0 ? 0.0 : segment.value / total;

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: segment.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(segment.icon, color: segment.color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        segment.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      _money(segment.value),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: _safeProgress(ratio),
                    minHeight: 6,
                    color: segment.color,
                    backgroundColor: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.9,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionGrid extends StatelessWidget {
  final List<_HubAction> actions;

  const _ActionGrid({required this.actions});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 720 ? 3 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: columns == 3 ? 1.6 : 1.05,
          ),
          itemCount: actions.length,
          itemBuilder: (context, index) => _ActionTile(action: actions[index]),
        );
      },
    );
  }
}

class _ActionTile extends StatelessWidget {
  final _HubAction action;

  const _ActionTile({required this.action});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.65)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => action.screen),
            ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: action.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(action.icon, color: action.color),
                  ),
                  const Spacer(),
                  Icon(Icons.arrow_forward, size: 18, color: scheme.primary),
                ],
              ),
              const Spacer(),
              Text(
                action.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                action.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              Text(
                action.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: action.color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ControlStrip extends StatelessWidget {
  const ControlStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = const [
      (Icons.lock_outline, 'Лимиты'),
      (Icons.verified_user_outlined, 'Контроль'),
      (Icons.history, 'История'),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children:
            items
                .map(
                  (item) => Chip(
                    avatar: Icon(item.$1, size: 16),
                    label: Text(item.$2),
                    visualDensity: VisualDensity.compact,
                  ),
                )
                .toList(),
      ),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  final String message;

  const _InlineNotice({required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
    );
  }
}

class _EmptyMoneyState extends StatelessWidget {
  const _EmptyMoneyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text('Нет доступных финансовых разделов.'),
      ),
    );
  }
}

class _StackedBudgetPart {
  final double value;
  final Color color;

  const _StackedBudgetPart(this.value, this.color);
}

class _ChartSegment {
  final String label;
  final double value;
  final Color color;
  final IconData icon;

  const _ChartSegment({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });
}

class _MonthComparisonPoint {
  final String label;
  final double income;
  final double expenses;

  const _MonthComparisonPoint({
    required this.label,
    required this.income,
    required this.expenses,
  });
}

class _RingProgressPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color backgroundColor;

  const _RingProgressPainter({
    required this.progress,
    required this.color,
    required this.backgroundColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 12.0;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (math.min(size.width, size.height) - strokeWidth) / 2,
    );
    final backgroundPaint =
        Paint()
          ..color = backgroundColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round;
    final progressPaint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi / 2, math.pi * 2, false, backgroundPaint);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * _safeProgress(progress),
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.backgroundColor != backgroundColor;
  }
}

class _DonutChartPainter extends CustomPainter {
  final List<_ChartSegment> segments;
  final Color backgroundColor;

  const _DonutChartPainter({
    required this.segments,
    required this.backgroundColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 24.0;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (math.min(size.width, size.height) - strokeWidth) / 2,
    );
    final backgroundPaint =
        Paint()
          ..color = backgroundColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth;
    canvas.drawArc(rect, 0, math.pi * 2, false, backgroundPaint);

    final activeSegments =
        segments.where((segment) => segment.value > 0).toList();
    final total = activeSegments.fold(0.0, (sum, item) => sum + item.value);
    if (total <= 0) return;

    var start = -math.pi / 2;
    final gap = activeSegments.length == 1 ? 0.0 : 0.018;
    for (final segment in activeSegments) {
      final sweep = (segment.value / total) * math.pi * 2;
      final paint =
          Paint()
            ..color = segment.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth;
      canvas.drawArc(rect, start, math.max(0.0, sweep - gap), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.segments != segments ||
        oldDelegate.backgroundColor != backgroundColor;
  }
}

class _ComparisonLineChartPainter extends CustomPainter {
  final List<_MonthComparisonPoint> points;
  final Color incomeColor;
  final Color expenseColor;
  final Color gridColor;
  final Color textColor;

  const _ComparisonLineChartPainter({
    required this.points,
    required this.incomeColor,
    required this.expenseColor,
    required this.gridColor,
    required this.textColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final chartRect = Rect.fromLTWH(
      34,
      10,
      math.max(1, size.width - 44),
      math.max(1, size.height - 38),
    );
    final maxValue = points.fold<double>(
      0,
      (max, point) => math.max(max, math.max(point.income, point.expenses)),
    );
    final chartMax = maxValue <= 0 ? 1.0 : maxValue * 1.12;
    final gridPaint =
        Paint()
          ..color = gridColor.withValues(alpha: 0.65)
          ..strokeWidth = 1;

    for (var i = 0; i <= 3; i++) {
      final y = chartRect.top + chartRect.height * i / 3;
      canvas.drawLine(
        Offset(chartRect.left, y),
        Offset(chartRect.right, y),
        gridPaint,
      );
      final labelValue = chartMax * (3 - i) / 3;
      _paintChartText(
        canvas,
        _compactNumber(labelValue),
        Offset(0, y - 7),
        fontSize: 9,
      );
    }

    void drawSeries(
      double Function(_MonthComparisonPoint point) getValue,
      Color color,
    ) {
      final paint =
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round;
      final dotPaint =
          Paint()
            ..color = color
            ..style = PaintingStyle.fill;
      final path = Path();

      for (var index = 0; index < points.length; index++) {
        final dx =
            points.length == 1
                ? chartRect.center.dx
                : chartRect.left +
                    chartRect.width * index / (points.length - 1);
        final value = getValue(points[index]);
        final dy =
            chartRect.bottom -
            (value / chartMax).clamp(0.0, 1.0) * chartRect.height;
        final point = Offset(dx, dy);
        if (index == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }

      canvas.drawPath(path, paint);
      for (var index = 0; index < points.length; index++) {
        final dx =
            points.length == 1
                ? chartRect.center.dx
                : chartRect.left +
                    chartRect.width * index / (points.length - 1);
        final value = getValue(points[index]);
        final dy =
            chartRect.bottom -
            (value / chartMax).clamp(0.0, 1.0) * chartRect.height;
        canvas.drawCircle(Offset(dx, dy), 3.2, dotPaint);
      }
    }

    drawSeries((point) => point.income, incomeColor);
    drawSeries((point) => point.expenses, expenseColor);

    for (var index = 0; index < points.length; index++) {
      final dx =
          points.length == 1
              ? chartRect.center.dx
              : chartRect.left + chartRect.width * index / (points.length - 1);
      _paintChartText(
        canvas,
        points[index].label,
        Offset(dx, chartRect.bottom + 8),
        centered: true,
        fontSize: 10,
      );
    }
  }

  void _paintChartText(
    Canvas canvas,
    String text,
    Offset offset, {
    bool centered = false,
    double fontSize = 10,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: textColor,
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      centered ? Offset(offset.dx - painter.width / 2, offset.dy) : offset,
    );
  }

  @override
  bool shouldRepaint(covariant _ComparisonLineChartPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.incomeColor != incomeColor ||
        oldDelegate.expenseColor != expenseColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.textColor != textColor;
  }
}

class _HubAction {
  final IconData icon;
  final String title;
  final String subtitle;
  final String value;
  final Color color;
  final Widget screen;

  const _HubAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.color,
    required this.screen,
  });
}

int? _monthIndex(DateTime date, List<DateTime> months) {
  for (var index = 0; index < months.length; index++) {
    if (months[index].year == date.year && months[index].month == date.month) {
      return index;
    }
  }
  return null;
}

String _monthLabel(DateTime month) {
  const labels = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return labels[month.month - 1];
}

String _compactNumber(double value) {
  if (!value.isFinite || value <= 0) return '0';
  if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}m';
  if (value >= 1000) return '${(value / 1000).toStringAsFixed(0)}k';
  return value.toStringAsFixed(0);
}

String _categoryLabel(String category) {
  switch (category) {
    case 'school':
      return 'School';
    case 'medicine':
      return 'Medicine';
    case 'food':
      return 'Food';
    case 'transport':
      return 'Transport';
    case 'activities/clubs':
      return 'Activities';
    default:
      return 'Other';
  }
}

IconData _categoryIcon(String category) {
  switch (category) {
    case 'school':
      return Icons.school_outlined;
    case 'medicine':
      return Icons.medical_services_outlined;
    case 'food':
      return Icons.restaurant_outlined;
    case 'transport':
      return Icons.directions_bus_outlined;
    case 'activities/clubs':
      return Icons.sports_soccer_outlined;
    default:
      return Icons.more_horiz;
  }
}

Color _categoryColor(String category) {
  switch (category) {
    case 'school':
      return const Color(0xFF2563EB);
    case 'medicine':
      return const Color(0xFF16A34A);
    case 'food':
      return const Color(0xFFF97316);
    case 'transport':
      return const Color(0xFF7C3AED);
    case 'activities/clubs':
      return const Color(0xFFEAB308);
    default:
      return const Color(0xFF64748B);
  }
}

String _money(double value) {
  if (!value.isFinite) return '--';
  final whole = value.abs() % 1 == 0;
  return '${value.toStringAsFixed(whole ? 0 : 2)} ₸';
}
