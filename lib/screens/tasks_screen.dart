import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/family_member.dart';
import '../models/task.dart';
import '../widgets/service_scope.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  List<Task> _tasks = [];
  Map<String, FamilyMember> _membersByUid = {};
  bool _loading = true;
  final _controller = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final loc = ServiceScope.of(context);
    final tasks = await loc.taskRepo.getAll();
    final current = loc.roles.currentMember;
    final members =
        current?.familyId == null
            ? await loc.roles.getAllMembers()
            : await loc.familyService.getFamilyMembers(current!.familyId!);
    if (mounted) {
      setState(() {
        _tasks = tasks;
        _membersByUid = {for (final member in members) member.uid: member};
        _loading = false;
      });
    }
  }

  void _showAddDialog() {
    _controller.clear();
    final l = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder:
          (_) => AlertDialog(
            title: Text(l.addTask),
            content: TextField(
              controller: _controller,
              decoration: InputDecoration(labelText: l.taskTitle),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l.cancel),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (_controller.text.trim().isEmpty) return;
                  final loc = ServiceScope.of(context);
                  await loc.taskRepo.add(Task(title: _controller.text.trim()));
                  if (mounted) Navigator.pop(context);
                  await _load();
                },
                child: Text(l.add),
              ),
            ],
          ),
    );
  }

  Future<void> _updateFoodOrderStatus(Task task, String status) async {
    final loc = ServiceScope.of(context);
    try {
      if (!_isAssignedToCurrent(task)) {
        throw StateError('Only the assigned parent can update this order.');
      }
      if (status == taskStatusPurchased && !task.isDone) {
        final amount = task.amount ?? _amountFromDescription(task.description);
        if (amount <= 0) {
          throw StateError('Food order amount is missing.');
        }
        await loc.familyFinanceService.recordFoodPurchase(
          title: task.title,
          amount: amount,
        );
      }
      await loc.taskRepo.update(
        task.copyWith(
          status: status,
          isDone: status == taskStatusPurchased ? true : task.isDone,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(taskStatusLabel(status))));
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _toggleGeneralTask(Task task) async {
    final loc = ServiceScope.of(context);
    await loc.taskRepo.toggleDone(task);
    await _load();
  }

  Future<void> _deleteTask(Task task) async {
    final loc = ServiceScope.of(context);
    await loc.taskRepo.delete(task.id!);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.tasks), backgroundColor: Colors.teal),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddDialog,
        child: const Icon(Icons.add),
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _tasks.isEmpty
              ? Center(child: Text(l.noTasksYet))
              : RefreshIndicator(
                onRefresh: _load,
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  itemCount: _tasks.length,
                  itemBuilder: (context, index) {
                    final task = _tasks[index];
                    return _TaskCard(
                      task: task,
                      membersByUid: _membersByUid,
                      canHandleFoodOrder: _canHandleFoodOrder(task),
                      onGeneralToggle: () => _toggleGeneralTask(task),
                      onDelete: () => _deleteTask(task),
                      onStatusChange:
                          (status) => _updateFoodOrderStatus(task, status),
                    );
                  },
                ),
              ),
    );
  }

  bool _canHandleFoodOrder(Task task) {
    return _isAssignedToCurrent(task);
  }

  bool _isAssignedToCurrent(Task task) {
    final current = ServiceScope.of(context).roles.currentMember;
    return current != null && task.assignedTo == current.uid;
  }
}

class _TaskCard extends StatelessWidget {
  final Task task;
  final Map<String, FamilyMember> membersByUid;
  final bool canHandleFoodOrder;
  final VoidCallback onGeneralToggle;
  final VoidCallback onDelete;
  final ValueChanged<String> onStatusChange;

  const _TaskCard({
    required this.task,
    required this.membersByUid,
    required this.canHandleFoodOrder,
    required this.onGeneralToggle,
    required this.onDelete,
    required this.onStatusChange,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final assigned = _name(task.assignedTo);
    final creator = _name(task.createdBy);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (task.isFoodOrder)
                  Icon(Icons.shopping_basket_outlined, color: scheme.primary)
                else
                  Checkbox(
                    value: task.isDone,
                    onChanged: (_) => onGeneralToggle(),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          decoration:
                              task.isDone ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      if (task.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(task.description),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: onDelete,
                ),
              ],
            ),
            if (task.isFoodOrder) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _StatusChip(status: task.status),
                  if (task.amount != null)
                    Chip(
                      avatar: const Icon(Icons.payments_outlined, size: 16),
                      label: Text(_money(task.amount!)),
                    ),
                  if (assigned != null)
                    Chip(
                      avatar: const Icon(
                        Icons.assignment_ind_outlined,
                        size: 16,
                      ),
                      label: Text('Assigned: $assigned'),
                    ),
                  if (creator != null)
                    Chip(
                      avatar: const Icon(
                        Icons.person_add_alt_outlined,
                        size: 16,
                      ),
                      label: Text('Created by: $creator'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _FoodOrderActions(
                status: task.status,
                enabled: canHandleFoodOrder,
                onStatusChange: onStatusChange,
              ),
              if (!canHandleFoodOrder && task.status != taskStatusPurchased)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Only the assigned parent can update this order.',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  String? _name(String? uid) {
    if (uid == null || uid.isEmpty) return null;
    return membersByUid[uid]?.name ?? uid;
  }
}

class _FoodOrderActions extends StatelessWidget {
  final String status;
  final bool enabled;
  final ValueChanged<String> onStatusChange;

  const _FoodOrderActions({
    required this.status,
    required this.enabled,
    required this.onStatusChange,
  });

  @override
  Widget build(BuildContext context) {
    if (status == taskStatusPurchased) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: Text('Purchased and recorded in food expenses.'),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (status == taskStatusWaiting)
          OutlinedButton.icon(
            onPressed:
                enabled ? () => onStatusChange(taskStatusInProgress) : null,
            icon: const Icon(Icons.play_arrow_outlined),
            label: const Text('Start'),
          ),
        FilledButton.icon(
          onPressed: enabled ? () => onStatusChange(taskStatusPurchased) : null,
          icon: const Icon(Icons.check_circle_outline),
          label: const Text('Purchased'),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      taskStatusInProgress => Colors.orange,
      taskStatusPurchased => Colors.green,
      _ => Theme.of(context).colorScheme.primary,
    };
    return Chip(
      avatar: Icon(Icons.flag_outlined, size: 16, color: color),
      label: Text(taskStatusLabel(status)),
      side: BorderSide(color: color.withValues(alpha: 0.35)),
      backgroundColor: color.withValues(alpha: 0.10),
    );
  }
}

double _amountFromDescription(String description) {
  final match = RegExp(
    r'Total:\s*([0-9]+(?:[.,][0-9]+)?)',
  ).firstMatch(description);
  if (match == null) return 0;
  return double.tryParse(match.group(1)!.replaceAll(',', '.')) ?? 0;
}

String _money(double value) {
  final rounded = value.roundToDouble();
  final text =
      (value - rounded).abs() < 0.01
          ? rounded.toStringAsFixed(0)
          : value.toStringAsFixed(2);
  return '$text ₸';
}
