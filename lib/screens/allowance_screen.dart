import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/allowance.dart';
import '../models/child.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/service_scope.dart';

class AllowanceScreen extends StatefulWidget {
  final int? childId;

  const AllowanceScreen({super.key, this.childId});

  @override
  State<AllowanceScreen> createState() => _AllowanceScreenState();
}

class _AllowanceScreenState extends State<AllowanceScreen> {
  bool _loaded = false;
  bool _loading = true;
  String? _error;
  List<Child> _children = [];
  List<Allowance> _allowances = [];
  List<AllowanceTransaction> _transactions = [];
  Child? _detailChild;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  FamilyRole? get _role => ServiceScope.of(context).roles.currentRole;
  bool get _canManage =>
      ServiceScope.of(context).roles.can(Permission.manageAllowance);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final locator = ServiceScope.of(context);
      final member = locator.roles.currentMember;
      final familyId = member?.familyId;
      var children = await locator.childRepo.getVisibleForFamily(familyId);
      if (member?.role == FamilyRole.child) {
        children =
            children
                .where((child) => child.linkedUserId == member?.uid)
                .toList();
      }
      final childIds = children.map((c) => c.id).whereType<int>().toSet();
      var allowances = await locator.allowanceService.getAllAllowances();
      allowances =
          allowances.where((a) => childIds.contains(a.childId)).toList();

      Child? detailChild;
      if (widget.childId != null) {
        detailChild = _findChildById(children, widget.childId!);
      } else if (member?.role == FamilyRole.child) {
        detailChild = _findLinkedChild(children, member!.uid);
      }

      List<AllowanceTransaction> transactions = [];
      final allowance =
          detailChild?.id == null
              ? null
              : _allowanceFor(allowances, detailChild!.id!);
      if (allowance != null) {
        transactions = await locator.allowanceService
            .getTransactionsForAllowance(allowance.id);
      }

      if (!mounted) return;
      setState(() {
        _children = children;
        _allowances = allowances;
        _detailChild = detailChild;
        _transactions = transactions;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Child? _findChildById(List<Child> children, int id) {
    for (final child in children) {
      if (child.id == id) return child;
    }
    return null;
  }

  Child? _findLinkedChild(List<Child> children, String uid) {
    for (final child in children) {
      if (child.linkedUserId == uid) return child;
    }
    return null;
  }

  Allowance? _allowanceFor(List<Allowance> allowances, int childId) {
    for (final allowance in allowances) {
      if (allowance.childId == childId) return allowance;
    }
    return null;
  }

  Future<void> _openChild(Child child) async {
    if (child.id == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AllowanceScreen(childId: child.id)),
    );
    await _load();
  }

  Future<void> _showSetAllowanceDialog(
    Child child,
    Allowance? allowance,
  ) async {
    if (child.id == null) return;
    final controller = TextEditingController(
      text:
          allowance == null || allowance.weeklyAmount == 0
              ? ''
              : allowance.weeklyAmount.toStringAsFixed(0),
    );
    final monthlyLimitController = TextEditingController(
      text:
          allowance == null || allowance.monthlySpendingLimit == 0
              ? ''
              : allowance.monthlySpendingLimit.toStringAsFixed(0),
    );
    final singleLimitController = TextEditingController(
      text:
          allowance == null || allowance.singleTransactionLimit == 0
              ? ''
              : allowance.singleTransactionLimit.toStringAsFixed(0),
    );

    final saved = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text('Лимиты для ${child.name}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Начисление в неделю',
                    suffixText: '₸',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.account_balance_wallet),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: monthlyLimitController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Лимит трат в месяц',
                    hintText: '0 = без лимита',
                    suffixText: '₸',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.calendar_month),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: singleLimitController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Лимит одной покупки',
                    hintText: '0 = без лимита',
                    suffixText: '₸',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.price_check),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Сохранить'),
              ),
            ],
          ),
    );
    if (saved != true) return;

    final amount = double.tryParse(controller.text.trim().replaceAll(',', '.'));
    final monthlyLimit = _parseOptionalMoney(monthlyLimitController.text);
    final singleLimit = _parseOptionalMoney(singleLimitController.text);
    if (amount == null ||
        amount < 0 ||
        monthlyLimit == null ||
        singleLimit == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введи корректные суммы лимитов.')),
      );
      return;
    }

    if (!mounted) return;
    final locator = ServiceScope.of(context);
    final parentId = locator.roles.currentMember?.id;
    if (parentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось определить родителя.')),
      );
      return;
    }

    try {
      await locator.allowanceService.createOrUpdateAllowance(
        childId: child.id!,
        parentId: parentId,
        weeklyAmount: amount,
        monthlySpendingLimit: monthlyLimit,
        singleTransactionLimit: singleLimit,
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Лимит для ${child.name} сохранён.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Не удалось сохранить лимит: $e')));
    }
  }

  Future<void> _showMoneyDialog({
    required Child child,
    required Allowance allowance,
    required bool credit,
  }) async {
    final amountController = TextEditingController();
    final descriptionController = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(credit ? 'Пополнить счёт' : 'Записать трату'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountController,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Сумма',
                    suffixText: '₸',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.payments),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descriptionController,
                  decoration: InputDecoration(
                    labelText: credit ? 'Причина' : 'На что потрачено',
                    hintText:
                        credit ? 'Например: подарок' : 'Например: сладости',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.notes),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(credit ? 'Пополнить' : 'Записать'),
              ),
            ],
          ),
    );
    if (saved != true) return;

    final amount = double.tryParse(
      amountController.text.trim().replaceAll(',', '.'),
    );
    if (amount == null || amount <= 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Введи сумму больше нуля.')));
      return;
    }
    if (!credit && amount > allowance.currentBalance) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'На счёте ${child.name} только ${_formatMoney(allowance.currentBalance)}.',
          ),
        ),
      );
      return;
    }

    final description = descriptionController.text.trim();
    if (!mounted) return;
    final allowanceService = ServiceScope.of(context).allowanceService;
    try {
      if (credit) {
        await allowanceService.creditAllowance(
          allowance.id,
          amount,
          description:
              description.isEmpty ? 'Пополнение от родителя' : description,
        );
      } else {
        await allowanceService.debitAllowance(
          allowance.id,
          amount,
          description: description.isEmpty ? 'Трата ребёнка' : description,
        );
      }
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(credit ? 'Счёт пополнен.' : 'Трата записана.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Операция не выполнена: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final title =
        _detailChild == null
            ? 'Карманные деньги'
            : 'Деньги: ${_detailChild!.name}';
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Обновить',
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
          const GlobalAppBarActions(color: Colors.white),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _ErrorState(message: _error!, onRetry: _load);

    if (_detailChild != null || _role == FamilyRole.child) {
      return _buildDetail();
    }
    return _buildOverview();
  }

  Widget _buildOverview() {
    final totalBalance = _allowances.fold<double>(
      0,
      (sum, allowance) => sum + allowance.currentBalance,
    );
    final weeklyTotal = _allowances.fold<double>(
      0,
      (sum, allowance) => sum + allowance.weeklyAmount,
    );
    final overLimit = _allowances.where((a) => a.isOverBudget).length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _AllowanceRoleBanner(role: _role, canManage: _canManage),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  icon: Icons.account_balance_wallet,
                  label: 'Баланс',
                  value: _formatMoney(totalBalance),
                  color: Colors.teal,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricCard(
                  icon: Icons.tune,
                  label: 'Лимиты',
                  value: _formatMoney(weeklyTotal),
                  color: Colors.indigo,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricCard(
                  icon: Icons.warning_amber,
                  label: 'Превышения',
                  value: '$overLimit',
                  color: overLimit > 0 ? Colors.red : Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_children.isEmpty)
            const _NoChildrenState()
          else
            ..._children.map((child) {
              final allowance =
                  child.id == null
                      ? null
                      : _allowanceFor(_allowances, child.id!);
              return _ChildAllowanceCard(
                child: child,
                allowance: allowance,
                canManage: _canManage,
                onOpen: () => _openChild(child),
                onSetLimit: () => _showSetAllowanceDialog(child, allowance),
                onCredit:
                    allowance == null
                        ? null
                        : () => _showMoneyDialog(
                          child: child,
                          allowance: allowance,
                          credit: true,
                        ),
                onDebit:
                    allowance == null
                        ? null
                        : () => _showMoneyDialog(
                          child: child,
                          allowance: allowance,
                          credit: false,
                        ),
              );
            }),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildDetail() {
    final child = _detailChild;
    if (child == null || child.id == null) {
      return _MissingChildState(role: _role);
    }

    final allowance = _allowanceFor(_allowances, child.id!);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (allowance == null)
            _NoAllowanceCard(
              child: child,
              canManage: _canManage,
              onSetLimit: () => _showSetAllowanceDialog(child, null),
            )
          else ...[
            _BalanceCard(allowance: allowance),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _MetricCard(
                    icon: Icons.trending_up,
                    label: 'Заработано',
                    value: _formatMoney(allowance.monthEarned),
                    color: Colors.green,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MetricCard(
                    icon: Icons.shopping_bag_outlined,
                    label: 'Потрачено',
                    value: _formatMoney(allowance.monthSpent),
                    color: Colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _LimitProgressCard(allowance: allowance),
            if (_canManage) ...[
              const SizedBox(height: 12),
              _DetailActions(
                onSetLimit: () => _showSetAllowanceDialog(child, allowance),
                onCredit:
                    () => _showMoneyDialog(
                      child: child,
                      allowance: allowance,
                      credit: true,
                    ),
                onDebit:
                    () => _showMoneyDialog(
                      child: child,
                      allowance: allowance,
                      credit: false,
                    ),
              ),
            ],
            const SizedBox(height: 18),
            Text(
              'История',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (_transactions.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'Операций пока нет',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ),
                ),
              )
            else
              ..._transactions.map((tx) => _TransactionTile(transaction: tx)),
          ],
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

class _AllowanceRoleBanner extends StatelessWidget {
  final FamilyRole? role;
  final bool canManage;

  const _AllowanceRoleBanner({required this.role, required this.canManage});

  @override
  Widget build(BuildContext context) {
    final title = canManage ? 'Родительский контроль' : 'Просмотр';
    final subtitle =
        canManage
            ? 'Настраивай лимиты, пополняй счёт и записывай траты ребёнка.'
            : role == FamilyRole.child
            ? 'Здесь виден баланс, награды за задачи и история трат.'
            : 'Можно смотреть лимиты и расходы без изменения денег.';
    final color =
        canManage
            ? Colors.teal
            : role == FamilyRole.child
            ? Colors.indigo
            : Colors.blueGrey;

    return Card(
      color: color,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              child: const Icon(Icons.savings, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (!canManage)
              const Icon(Icons.lock_outline, color: Colors.white54, size: 18),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _ChildAllowanceCard extends StatelessWidget {
  final Child child;
  final Allowance? allowance;
  final bool canManage;
  final VoidCallback onOpen;
  final VoidCallback onSetLimit;
  final VoidCallback? onCredit;
  final VoidCallback? onDebit;

  const _ChildAllowanceCard({
    required this.child,
    required this.allowance,
    required this.canManage,
    required this.onOpen,
    required this.onSetLimit,
    required this.onCredit,
    required this.onDebit,
  });

  @override
  Widget build(BuildContext context) {
    final account = allowance;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(child: Text(_initial(child.name))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        child.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        account == null
                            ? 'Счёт не настроен'
                            : 'Баланс ${_formatMoney(account.currentBalance)}',
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Открыть',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: onOpen,
                ),
              ],
            ),
            if (account != null) ...[
              const SizedBox(height: 12),
              _MiniProgress(allowance: account),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.receipt_long, size: 18),
                  label: const Text('История'),
                ),
                if (canManage)
                  OutlinedButton.icon(
                    onPressed: onSetLimit,
                    icon: const Icon(Icons.tune, size: 18),
                    label: Text(account == null ? 'Настроить' : 'Лимит'),
                  ),
                if (canManage && account != null) ...[
                  FilledButton.icon(
                    onPressed: onCredit,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Пополнить'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: onDebit,
                    icon: const Icon(Icons.remove, size: 18),
                    label: const Text('Трата'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final Allowance allowance;

  const _BalanceCard({required this.allowance});

  @override
  Widget build(BuildContext context) {
    final over = allowance.isOverBudget;
    return Card(
      color: over ? Colors.red.shade700 : Colors.teal.shade700,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Текущий баланс',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 8),
            Text(
              _formatMoney(allowance.currentBalance),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 36,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _BalanceStat(
                    label: 'Начисление/нед',
                    value: _formatMoney(allowance.weeklyAmount),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _BalanceStat(
                    label: over ? 'Превышено' : 'Осталось',
                    value:
                        over
                            ? _formatMoney(
                              allowance.monthSpent -
                                  allowance.activeSpendingLimit,
                            )
                            : _formatMoney(allowance.remainingBalance),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BalanceStat extends StatelessWidget {
  final String label;
  final String value;

  const _BalanceStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _LimitProgressCard extends StatelessWidget {
  final Allowance allowance;

  const _LimitProgressCard({required this.allowance});

  @override
  Widget build(BuildContext context) {
    final over = allowance.isOverBudget;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  over ? Icons.warning_amber : Icons.check_circle_outline,
                  color: over ? Colors.red : Colors.green,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    over ? 'Лимит превышен' : 'Расходы под контролем',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Text(
                  '${(allowance.budgetUsagePercent * 100).toStringAsFixed(0)}%',
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: allowance.budgetUsagePercent,
                minHeight: 9,
                color: over ? Colors.red : Colors.teal,
                backgroundColor: Colors.grey.shade200,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Месячный лимит: ${allowance.activeSpendingLimit == 0 ? 'без лимита' : _formatMoney(allowance.activeSpendingLimit)}'
              ' • Одна покупка: ${allowance.singleTransactionLimit == 0 ? 'без лимита' : _formatMoney(allowance.singleTransactionLimit)}',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniProgress extends StatelessWidget {
  final Allowance allowance;

  const _MiniProgress({required this.allowance});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Потрачено ${_formatMoney(allowance.monthSpent)}'),
            Text(
              allowance.activeSpendingLimit == 0
                  ? 'Без лимита'
                  : 'Лимит ${_formatMoney(allowance.activeSpendingLimit)}',
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: allowance.budgetUsagePercent,
            minHeight: 8,
            color: allowance.isOverBudget ? Colors.red : Colors.teal,
            backgroundColor: Colors.grey.shade200,
          ),
        ),
      ],
    );
  }
}

class _DetailActions extends StatelessWidget {
  final VoidCallback onSetLimit;
  final VoidCallback onCredit;
  final VoidCallback onDebit;

  const _DetailActions({
    required this.onSetLimit,
    required this.onCredit,
    required this.onDebit,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: onSetLimit,
          icon: const Icon(Icons.tune),
          label: const Text('Лимит'),
        ),
        FilledButton.icon(
          onPressed: onCredit,
          icon: const Icon(Icons.add),
          label: const Text('Пополнить'),
        ),
        FilledButton.tonalIcon(
          onPressed: onDebit,
          icon: const Icon(Icons.remove),
          label: const Text('Трата'),
        ),
      ],
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final AllowanceTransaction transaction;

  const _TransactionTile({required this.transaction});

  @override
  Widget build(BuildContext context) {
    final positive =
        transaction.type == 'credit' || transaction.type == 'chore_completion';
    final color = positive ? Colors.green : Colors.red;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(positive ? Icons.add : Icons.remove, color: color),
        ),
        title: Text(transaction.description ?? _typeLabel(transaction.type)),
        subtitle: Text(_dateLabel(transaction.transactionDate)),
        trailing: Text(
          '${positive ? '+' : '-'}${_formatMoney(transaction.amount)}',
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class _NoAllowanceCard extends StatelessWidget {
  final Child child;
  final bool canManage;
  final VoidCallback onSetLimit;

  const _NoAllowanceCard({
    required this.child,
    required this.canManage,
    required this.onSetLimit,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              size: 52,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 12),
            Text(
              'Счёт не настроен',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              canManage
                  ? 'Установи лимит для ${child.name}, чтобы учитывать карманные деньги.'
                  : 'Родитель ещё не включил карманные деньги.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
            if (canManage) ...[
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onSetLimit,
                icon: const Icon(Icons.tune),
                label: const Text('Настроить лимит'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NoChildrenState extends StatelessWidget {
  const _NoChildrenState();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            Icon(Icons.child_care, size: 52, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            const Text(
              'Нет детей в семье',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Добавь детей, чтобы настроить лимиты и карманные деньги.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ],
        ),
      ),
    );
  }
}

class _MissingChildState extends StatelessWidget {
  final FamilyRole? role;

  const _MissingChildState({required this.role});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.person_off_outlined,
              size: 52,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 12),
            const Text(
              'Профиль ребёнка не найден',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              role == FamilyRole.child
                  ? 'Попроси родителя связать твой профиль с ребёнком в семье.'
                  : 'Этот ребёнок недоступен в текущей семье.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 44),
            const SizedBox(height: 12),
            const Text(
              'Не удалось загрузить карманные деньги',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Повторить'),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatMoney(double value) {
  final isWhole = value == value.roundToDouble();
  return '${value.toStringAsFixed(isWhole ? 0 : 2)} ₸';
}

double? _parseOptionalMoney(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return 0;
  final parsed = double.tryParse(trimmed.replaceAll(',', '.'));
  if (parsed == null || parsed < 0) return null;
  return parsed;
}

String _initial(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '?';
  return trimmed.substring(0, 1).toUpperCase();
}

String _typeLabel(String type) {
  switch (type) {
    case 'chore_completion':
      return 'Награда за задачу';
    case 'credit':
      return 'Пополнение';
    case 'debit':
      return 'Трата';
    default:
      return 'Операция';
  }
}

String _dateLabel(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
}
