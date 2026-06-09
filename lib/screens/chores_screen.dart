import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/child.dart';
import '../models/chore.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/service_scope.dart';
import 'create_edit_chore_screen.dart';

class ChoresScreen extends StatefulWidget {
  const ChoresScreen({super.key});

  @override
  State<ChoresScreen> createState() => _ChoresScreenState();
}

class _ChoresScreenState extends State<ChoresScreen> {
  bool _loaded = false;
  bool _loading = true;
  String? _error;
  List<Child> _children = [];
  List<Chore> _chores = [];
  Child? _currentChild;
  _ChoreFilter _filter = _ChoreFilter.open;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final locator = ServiceScope.of(context);
      final member = locator.roles.currentMember;
      final familyId = member?.familyId;
      final children = await locator.childRepo.getVisibleForFamily(familyId);

      final Child? currentChild =
          member?.role == FamilyRole.child
              ? _findLinkedChild(children, member!.uid)
              : null;

      List<Chore> chores;
      if (member?.role == FamilyRole.child) {
        chores =
            currentChild?.id == null
                ? <Chore>[]
                : await locator.choreService.getChoresForChild(
                  currentChild!.id!,
                );
      } else {
        chores = await locator.choreService.getAllChores();
        final childIds = children.map((c) => c.id).whereType<int>().toSet();
        chores =
            chores.where((c) {
              if (c.assignedToId == null) return c.parentId == member?.id;
              return childIds.contains(c.assignedToId);
            }).toList();
      }

      if (!mounted) return;
      setState(() {
        _children = children;
        _currentChild = currentChild;
        _chores = chores;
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

  Child? _findLinkedChild(List<Child> children, String uid) {
    for (final child in children) {
      if (child.linkedUserId == uid) return child;
    }
    return null;
  }

  List<Chore> get _visibleChores {
    switch (_filter) {
      case _ChoreFilter.open:
        return _chores.where((c) => !c.isCompleted).toList();
      case _ChoreFilter.done:
        return _chores.where((c) => c.isCompleted).toList();
      case _ChoreFilter.all:
        return _chores;
    }
  }

  bool get _canCreate =>
      ServiceScope.of(context).roles.can(Permission.createChores);

  bool get _canManage => _canCreate;

  FamilyRole? get _role => ServiceScope.of(context).roles.currentRole;

  Future<void> _openCreate() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CreateEditChoreScreen(children: _children),
      ),
    );
    if (result == true) await _load();
  }

  Future<void> _openEdit(Chore chore) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder:
            (_) => CreateEditChoreScreen(chore: chore, children: _children),
      ),
    );
    if (result == true) await _load();
  }

  Future<void> _delete(Chore chore) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Удалить задачу?'),
            content: Text('“${chore.title}” исчезнет из списка ребёнка.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Удалить'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;

    if (!mounted) return;
    final choreService = ServiceScope.of(context).choreService;
    try {
      await choreService.deleteChore(chore.id);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Задача удалена.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Не удалось удалить задачу: $e')));
    }
  }

  Future<void> _complete(Chore chore) async {
    if (chore.isCompleted) return;
    try {
      await ServiceScope.of(context).choreService.completeChore(chore.id);
      await _load();
      if (!mounted) return;
      final reward =
          chore.rewardAmount > 0
              ? ' Награда ${_formatMoney(chore.rewardAmount)} ждет одобрения родителя.'
              : '';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Задача выполнена.$reward')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось завершить задачу: $e')),
      );
    }
  }

  bool _canComplete(Chore chore) {
    if (chore.isCompleted) return false;
    if (_role == FamilyRole.child) {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Задачи по дому'),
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
      floatingActionButton:
          _canCreate
              ? FloatingActionButton(
                onPressed: _openCreate,
                tooltip: 'Создать задачу',
                child: const Icon(Icons.add),
              )
              : null,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _ErrorState(message: _error!, onRetry: _load);
    }

    final childrenById = {
      for (final child in _children)
        if (child.id != null) child.id!: child,
    };
    final visible = _visibleChores;
    final openCount = _chores.where((c) => !c.isCompleted).length;
    final doneCount = _chores.length - openCount;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _RoleBanner(
            role: _role,
            canManage: _canManage,
            childName: _currentChild?.name,
          ),
          const SizedBox(height: 12),
          _SummaryRow(
            openCount: openCount,
            doneCount: doneCount,
            rewardTotal: _chores
                .where((c) => c.isCompleted)
                .fold<double>(0, (sum, c) => sum + c.rewardAmount),
          ),
          const SizedBox(height: 12),
          SegmentedButton<_ChoreFilter>(
            segments: const [
              ButtonSegment(
                value: _ChoreFilter.open,
                label: Text('Открытые'),
                icon: Icon(Icons.radio_button_unchecked),
              ),
              ButtonSegment(
                value: _ChoreFilter.done,
                label: Text('Готовые'),
                icon: Icon(Icons.check_circle_outline),
              ),
              ButtonSegment(
                value: _ChoreFilter.all,
                label: Text('Все'),
                icon: Icon(Icons.list_alt),
              ),
            ],
            selected: {_filter},
            onSelectionChanged:
                (value) => setState(() => _filter = value.first),
          ),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            _EmptyState(
              role: _role,
              hasChildren: _children.isNotEmpty,
              filter: _filter,
            )
          else
            ...visible.map(
              (chore) => _ChoreCard(
                chore: chore,
                child: childrenById[chore.assignedToId],
                canManage: _canManage,
                canComplete: _canComplete(chore),
                onComplete: () => _complete(chore),
                onEdit: () => _openEdit(chore),
                onDelete: () => _delete(chore),
              ),
            ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

enum _ChoreFilter { open, done, all }

class _RoleBanner extends StatelessWidget {
  final FamilyRole? role;
  final bool canManage;
  final String? childName;

  const _RoleBanner({
    required this.role,
    required this.canManage,
    required this.childName,
  });

  @override
  Widget build(BuildContext context) {
    final Color color;
    final IconData icon;
    final String title;
    final String subtitle;

    switch (role) {
      case FamilyRole.child:
        color = Colors.indigo;
        icon = Icons.child_care;
        title = childName == null ? 'Мои задачи' : 'Задачи: $childName';
        subtitle = 'Можно отмечать выполненное и зарабатывать награды.';
      case FamilyRole.caregiver:
        color = Colors.blueGrey;
        icon = Icons.visibility;
        title = 'Просмотр задач';
        subtitle = 'Можно видеть семейные задачи и помогать с контролем.';
      case FamilyRole.parent:
        color = Colors.teal;
        icon = Icons.supervisor_account;
        title = 'Родительский контроль';
        subtitle = 'Создавай задачи, назначай детей и задавай награды.';
      case FamilyRole.familyAdmin:
        color = Colors.deepPurple;
        icon = Icons.admin_panel_settings;
        title = 'Управление задачами';
        subtitle = 'Полный доступ к задачам и начислениям.';
      case FamilyRole.doctor:
        color = Colors.red;
        icon = Icons.medical_services_outlined;
        title = 'Doctor view';
        subtitle = 'Doctors do not have access to family chores.';
      case null:
        color = Colors.grey;
        icon = Icons.lock_outline;
        title = 'Задачи';
        subtitle = 'Роль пользователя не загружена.';
    }

    return Card(
      color: color,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              child: Icon(icon, color: Colors.white),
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

class _SummaryRow extends StatelessWidget {
  final int openCount;
  final int doneCount;
  final double rewardTotal;

  const _SummaryRow({
    required this.openCount,
    required this.doneCount,
    required this.rewardTotal,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _SummaryTile(
            icon: Icons.pending_actions,
            label: 'Открыто',
            value: '$openCount',
            color: Colors.orange,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryTile(
            icon: Icons.task_alt,
            label: 'Готово',
            value: '$doneCount',
            color: Colors.green,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryTile(
            icon: Icons.savings,
            label: 'Награды',
            value: _formatMoney(rewardTotal),
            color: Colors.teal,
          ),
        ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _SummaryTile({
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
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _ChoreCard extends StatelessWidget {
  final Chore chore;
  final Child? child;
  final bool canManage;
  final bool canComplete;
  final VoidCallback onComplete;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ChoreCard({
    required this.chore,
    required this.child,
    required this.canManage,
    required this.canComplete,
    required this.onComplete,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final completed = chore.isCompleted;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: completed,
              onChanged: canComplete ? (_) => onComplete() : null,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chore.title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      decoration: completed ? TextDecoration.lineThrough : null,
                      color: completed ? Colors.grey : null,
                    ),
                  ),
                  if (chore.description != null &&
                      chore.description!.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      chore.description!,
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _InfoChip(
                        icon: Icons.child_care,
                        label: child?.name ?? 'Не назначено',
                        color: Colors.indigo,
                      ),
                      _InfoChip(
                        icon: Icons.repeat,
                        label: _frequencyLabel(chore.frequency),
                        color: Colors.blueGrey,
                      ),
                      if (chore.dueDate != null)
                        _InfoChip(
                          icon: Icons.event,
                          label: _dateLabel(chore.dueDate!),
                          color: _isOverdue(chore) ? Colors.red : Colors.orange,
                        ),
                      if (chore.rewardAmount > 0)
                        _InfoChip(
                          icon: Icons.savings,
                          label: _formatMoney(chore.rewardAmount),
                          color: Colors.green,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (canManage)
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
                },
                itemBuilder:
                    (context) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: ListTile(
                          leading: Icon(Icons.edit),
                          title: Text('Изменить'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          leading: Icon(Icons.delete_outline),
                          title: Text('Удалить'),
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

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final FamilyRole? role;
  final bool hasChildren;
  final _ChoreFilter filter;

  const _EmptyState({
    required this.role,
    required this.hasChildren,
    required this.filter,
  });

  @override
  Widget build(BuildContext context) {
    final String title;
    final String subtitle;

    if (!hasChildren && role != FamilyRole.child) {
      title = 'Сначала добавь детей';
      subtitle = 'После этого можно будет назначать домашние задачи.';
    } else if (role == FamilyRole.child) {
      title = 'Задач пока нет';
      subtitle = 'Когда родитель назначит задачу, она появится здесь.';
    } else if (filter == _ChoreFilter.done) {
      title = 'Выполненных задач нет';
      subtitle = 'Отмеченные задачи будут попадать в этот список.';
    } else {
      title = 'Задач пока нет';
      subtitle = 'Нажми плюс, чтобы создать первую задачу для ребёнка.';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        child: Column(
          children: [
            Icon(Icons.checklist, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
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
              'Не удалось загрузить задачи',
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

String _frequencyLabel(String frequency) {
  switch (frequency) {
    case 'daily':
      return 'Каждый день';
    case 'weekly':
      return 'Каждую неделю';
    case 'monthly':
      return 'Каждый месяц';
    default:
      return 'Один раз';
  }
}

String _dateLabel(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = day.difference(today).inDays;
  if (diff == 0) return 'Сегодня';
  if (diff == 1) return 'Завтра';
  if (diff == -1) return 'Вчера';
  return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}';
}

bool _isOverdue(Chore chore) {
  if (chore.isCompleted || chore.dueDate == null) return false;
  final date = DateTime.tryParse(chore.dueDate!);
  if (date == null) return false;
  final now = DateTime.now();
  return DateTime(
    date.year,
    date.month,
    date.day,
  ).isBefore(DateTime(now.year, now.month, now.day));
}

String _formatMoney(double value) {
  final isWhole = value == value.roundToDouble();
  return '${value.toStringAsFixed(isWhole ? 0 : 2)} ₸';
}
