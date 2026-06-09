import 'package:flutter/material.dart';

import '../models/child.dart';
import '../models/chore.dart';
import '../widgets/service_scope.dart';

class CreateEditChoreScreen extends StatefulWidget {
  final Chore? chore;
  final List<Child>? children;
  final DateTime? initialDueDate;

  const CreateEditChoreScreen({
    super.key,
    this.chore,
    this.children,
    this.initialDueDate,
  });

  @override
  State<CreateEditChoreScreen> createState() => _CreateEditChoreScreenState();
}

class _CreateEditChoreScreenState extends State<CreateEditChoreScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _rewardController;

  List<Child> _children = [];
  bool _loadingChildren = true;
  bool _saving = false;
  bool _loaded = false;
  int? _assignedToId;
  String _frequency = 'once';
  DateTime? _dueDate;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.chore?.title ?? '');
    _descriptionController = TextEditingController(
      text: widget.chore?.description ?? '',
    );
    _rewardController = TextEditingController(
      text:
          widget.chore == null || widget.chore!.rewardAmount == 0
              ? ''
              : widget.chore!.rewardAmount.toStringAsFixed(0),
    );
    _assignedToId = widget.chore?.assignedToId;
    _frequency = widget.chore?.frequency ?? 'once';
    if (widget.chore?.dueDate != null) {
      _dueDate = DateTime.tryParse(widget.chore!.dueDate!);
    } else {
      _dueDate = widget.initialDueDate;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _loadChildren();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _rewardController.dispose();
    super.dispose();
  }

  Future<void> _loadChildren() async {
    if (widget.children != null) {
      _setChildren(widget.children!);
      return;
    }

    try {
      final locator = ServiceScope.of(context);
      final familyId = locator.roles.currentMember?.familyId;
      final children = await locator.childRepo.getVisibleForFamily(familyId);
      if (!mounted) return;
      _setChildren(children);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingChildren = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Не удалось загрузить детей: $e')));
    }
  }

  void _setChildren(List<Child> children) {
    final validIds = children.map((c) => c.id).whereType<int>().toSet();
    setState(() {
      _children = children;
      _loadingChildren = false;
      if (_assignedToId == null &&
          widget.chore == null &&
          validIds.isNotEmpty) {
        _assignedToId = validIds.first;
      }
    });
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (picked != null) {
      setState(() => _dueDate = picked);
    }
  }

  double _parseReward() {
    final text = _rewardController.text.trim().replaceAll(',', '.');
    return double.tryParse(text) ?? 0;
  }

  Future<void> _save() async {
    final validIds = _children.map((c) => c.id).whereType<int>().toSet();
    if (!_formKey.currentState!.validate()) return;
    if (_assignedToId == null || !validIds.contains(_assignedToId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Выбери ребёнка для задачи.')),
      );
      return;
    }

    final parentId = ServiceScope.of(context).roles.currentMember?.id;
    if (parentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось определить родителя.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final service = ServiceScope.of(context).choreService;
      final description = _descriptionController.text.trim();
      if (widget.chore == null) {
        await service.createChore(
          parentId: parentId,
          assignedToId: _assignedToId,
          title: _titleController.text.trim(),
          description: description.isEmpty ? null : description,
          frequency: _frequency,
          dueDate: _dueDate?.toIso8601String(),
          rewardAmount: _parseReward(),
        );
      } else {
        await service.updateChore(
          widget.chore!.copyWith(
            parentId: parentId,
            assignedToId: _assignedToId,
            title: _titleController.text.trim(),
            description: description.isEmpty ? null : description,
            frequency: _frequency,
            dueDate: _dueDate?.toIso8601String(),
            rewardAmount: _parseReward(),
          ),
        );
      }

      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.chore == null ? 'Задача создана.' : 'Задача обновлена.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить задачу: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.chore != null;
    final childIds = _children.map((c) => c.id).whereType<int>().toSet();
    final selectedChild =
        childIds.contains(_assignedToId) ? _assignedToId : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Изменить задачу' : 'Новая задача'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
      body: AbsorbPointer(
        absorbing: _saving,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _titleController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Задача',
                  hintText: 'Например: помыть посуду',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.task_alt),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Введи название задачи.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Описание',
                  hintText: 'Что именно нужно сделать',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.notes),
                ),
              ),
              const SizedBox(height: 14),
              if (_loadingChildren)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_children.isEmpty)
                Card(
                  color: Colors.orange.shade50,
                  child: const ListTile(
                    leading: Icon(Icons.child_care, color: Colors.orange),
                    title: Text('В семье пока нет детей'),
                    subtitle: Text('Добавь ребёнка, чтобы назначать задачи.'),
                  ),
                )
              else
                DropdownButtonFormField<int>(
                  key: ValueKey('child-$selectedChild-${_children.length}'),
                  initialValue: selectedChild,
                  decoration: const InputDecoration(
                    labelText: 'Назначить ребёнку',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.child_care),
                  ),
                  items:
                      _children
                          .where((child) => child.id != null)
                          .map(
                            (child) => DropdownMenuItem<int>(
                              value: child.id,
                              child: Text(child.name),
                            ),
                          )
                          .toList(),
                  onChanged: (value) => setState(() => _assignedToId = value),
                  validator:
                      (value) => value == null ? 'Выбери ребёнка.' : null,
                ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _frequency,
                decoration: const InputDecoration(
                  labelText: 'Повтор',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.repeat),
                ),
                items: const [
                  DropdownMenuItem(value: 'once', child: Text('Один раз')),
                  DropdownMenuItem(value: 'daily', child: Text('Каждый день')),
                  DropdownMenuItem(
                    value: 'weekly',
                    child: Text('Каждую неделю'),
                  ),
                  DropdownMenuItem(
                    value: 'monthly',
                    child: Text('Каждый месяц'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _frequency = value);
                },
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event),
                title: const Text('Срок'),
                subtitle: Text(
                  _dueDate == null
                      ? 'Без срока'
                      : '${_dueDate!.day.toString().padLeft(2, '0')}.${_dueDate!.month.toString().padLeft(2, '0')}.${_dueDate!.year}',
                ),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    if (_dueDate != null)
                      IconButton(
                        tooltip: 'Убрать срок',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _dueDate = null),
                      ),
                    IconButton(
                      tooltip: 'Выбрать дату',
                      icon: const Icon(Icons.calendar_month),
                      onPressed: _selectDate,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _rewardController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Награда за выполнение',
                  hintText: '0',
                  suffixText: '₸',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.savings),
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return null;
                  final parsed = double.tryParse(text.replaceAll(',', '.'));
                  if (parsed == null || parsed < 0) {
                    return 'Введи корректную сумму.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Если у ребёнка есть счёт карманных денег, сумма начислится автоматически после выполнения задачи.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _children.isEmpty || _saving ? null : _save,
                icon:
                    _saving
                        ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : Icon(editing ? Icons.save : Icons.add_task),
                label: Text(editing ? 'Сохранить' : 'Создать задачу'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
