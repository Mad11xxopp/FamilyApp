import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/constants.dart';
import '../models/activity.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/service_scope.dart';

class ActivitiesPage extends StatefulWidget {
  const ActivitiesPage({super.key});

  @override
  State<ActivitiesPage> createState() => _ActivitiesPageState();
}

class _ActivitiesPageState extends State<ActivitiesPage>
    with SingleTickerProviderStateMixin {
  static const _statuses = [
    ActivityStatus.upcoming,
    ActivityStatus.inProgress,
    ActivityStatus.completed,
  ];

  late final TabController _tabController;
  final _searchController = TextEditingController();

  List<Activity> _activities = [];
  bool _loaded = false;
  bool _loading = true;
  String? _error;
  String _query = '';

  bool get _canManage {
    final role = ServiceScope.of(context).roles.currentRole;
    return role == FamilyRole.parent || role == FamilyRole.familyAdmin;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _statuses.length, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final activities = await ServiceScope.of(
        context,
      ).activityService.getActivities(query: _query);
      if (!mounted) return;
      setState(() {
        _activities = activities;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  List<Activity> _filtered(ActivityStatus status) {
    final clean = _query.trim().toLowerCase();
    return _activities.where((activity) {
      if (activity.status != status) return false;
      if (clean.isEmpty) return true;
      return activity.title.toLowerCase().contains(clean) ||
          activity.category.toLowerCase().contains(clean);
    }).toList();
  }

  Future<void> _openEditor({Activity? activity}) async {
    final result = await showModalBottomSheet<Activity>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ActivityEditorSheet(activity: activity),
    );
    if (result == null || !mounted) return;

    await _mutate(() async {
      final service = ServiceScope.of(context).activityService;
      return activity == null
          ? service.createActivity(result)
          : service.updateActivity(result.copyWith(id: activity.id));
    });
  }

  Future<void> _deleteActivity(Activity activity) async {
    if (activity.id == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: const Text('Delete event?'),
            content: Text(activity.title),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
    );
    if (confirm != true || !mounted) return;

    await _mutate(() async {
      await ServiceScope.of(
        context,
      ).activityService.deleteActivity(activity.id!);
      return activity;
    });
  }

  Future<void> _changeStatus(Activity activity, ActivityStatus status) async {
    if (activity.id == null) return;
    await _mutate(
      () => ServiceScope.of(
        context,
      ).activityService.updateActivity(activity.copyWith(status: status)),
    );
  }

  Future<void> _mutate(Future<Activity?> Function() action) async {
    try {
      final saved = await action();
      if (saved == null) {
        throw StateError('Backend session is not ready for changes.');
      }
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Event update failed: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Events'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
          const GlobalAppBarActions(),
        ],
      ),
      floatingActionButton:
          _canManage
              ? FloatingActionButton.extended(
                onPressed: () => _openEditor(),
                icon: const Icon(Icons.add),
                label: const Text('Event'),
              )
              : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onChanged:
                  (value) => setState(() {
                    _query = value;
                  }),
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'Search events',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: scheme.surfaceContainerHighest.withValues(
                  alpha: 0.48,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
            ),
          ),
          TabBar(
            controller: _tabController,
            labelColor: scheme.primary,
            unselectedLabelColor: scheme.onSurfaceVariant,
            indicatorColor: scheme.primary,
            indicatorWeight: 3,
            tabs: [for (final status in _statuses) Tab(text: status.label)],
          ),
          Expanded(
            child:
                _loading && _activities.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                    ? _ErrorState(message: _error!, onRetry: _load)
                    : TabBarView(
                      controller: _tabController,
                      children: [
                        for (final status in _statuses)
                          _ActivityCollection(
                            activities: _filtered(status),
                            canManage: _canManage,
                            onRefresh: _load,
                            onEdit:
                                (activity) => _openEditor(activity: activity),
                            onDelete: _deleteActivity,
                            onStatusChange: _changeStatus,
                          ),
                      ],
                    ),
          ),
        ],
      ),
    );
  }
}

class _ActivityCollection extends StatelessWidget {
  final List<Activity> activities;
  final bool canManage;
  final Future<void> Function() onRefresh;
  final ValueChanged<Activity> onEdit;
  final ValueChanged<Activity> onDelete;
  final void Function(Activity activity, ActivityStatus status) onStatusChange;

  const _ActivityCollection({
    required this.activities,
    required this.canManage,
    required this.onRefresh,
    required this.onEdit,
    required this.onDelete,
    required this.onStatusChange,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (activities.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: const [_EmptyState()],
            );
          }

          final columns =
              constraints.maxWidth >= 1000
                  ? 3
                  : constraints.maxWidth >= 680
                  ? 2
                  : 1;
          if (columns == 1) {
            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: activities.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder:
                  (context, index) => _ActivityCard(
                    activity: activities[index],
                    compact: false,
                    canManage: canManage && activities[index].canManage,
                    onEdit: onEdit,
                    onDelete: onDelete,
                    onStatusChange: onStatusChange,
                  ),
            );
          }

          return GridView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: columns == 3 ? 0.88 : 0.82,
            ),
            itemCount: activities.length,
            itemBuilder:
                (context, index) => _ActivityCard(
                  activity: activities[index],
                  compact: true,
                  canManage: canManage && activities[index].canManage,
                  onEdit: onEdit,
                  onDelete: onDelete,
                  onStatusChange: onStatusChange,
                ),
          );
        },
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  final Activity activity;
  final bool compact;
  final bool canManage;
  final ValueChanged<Activity> onEdit;
  final ValueChanged<Activity> onDelete;
  final void Function(Activity activity, ActivityStatus status) onStatusChange;

  const _ActivityCard({
    required this.activity,
    required this.compact,
    required this.canManage,
    required this.onEdit,
    required this.onDelete,
    required this.onStatusChange,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dateText = DateFormat('MMM d, yyyy | h:mm a').format(activity.date);

    return Material(
      color: scheme.surface,
      elevation: 1.5,
      shadowColor: scheme.shadow.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showDetails(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: compact ? 150 : 178,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    activity.effectiveImageUrl,
                    fit: BoxFit.cover,
                    errorBuilder:
                        (_, __, ___) => ColoredBox(
                          color: scheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.local_activity_outlined,
                            size: 42,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: _DateBadge(date: activity.date),
                  ),
                  Positioned(
                    right: 10,
                    top: 10,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _StatusBadge(status: activity.status),
                        if (canManage) ...[
                          const SizedBox(width: 6),
                          _ActivityMenu(
                            activity: activity,
                            onEdit: onEdit,
                            onDelete: onDelete,
                            onStatusChange: onStatusChange,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    activity.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    activity.description.isEmpty
                        ? '${activity.categoryLabel} event'
                        : activity.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _MetaLine(
                          text:
                              '${activity.visibilityLabel} | ${activity.categoryLabel} Event',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          dateText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: scheme.outlineVariant),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _CreatorAvatar(activity: activity),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Created by',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                            Text(
                              activity.createdByName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder:
          (context) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        activity.title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _StatusBadge(status: activity.status),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  activity.description.isEmpty
                      ? '${activity.categoryLabel} event'
                      : activity.description,
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(label: Text(activity.categoryLabel)),
                    Chip(label: Text(activity.visibilityLabel)),
                    Chip(
                      avatar: const Icon(Icons.schedule, size: 16),
                      label: Text(
                        DateFormat(
                          'MMM d, yyyy | h:mm a',
                        ).format(activity.date),
                      ),
                    ),
                  ],
                ),
                if (canManage) ...[
                  const SizedBox(height: 18),
                  _StatusActionBar(
                    activity: activity,
                    onStatusChange: (status) {
                      Navigator.pop(context);
                      onStatusChange(activity, status);
                    },
                  ),
                ],
              ],
            ),
          ),
    );
  }
}

class _ActivityMenu extends StatelessWidget {
  final Activity activity;
  final ValueChanged<Activity> onEdit;
  final ValueChanged<Activity> onDelete;
  final void Function(Activity activity, ActivityStatus status) onStatusChange;

  const _ActivityMenu({
    required this.activity,
    required this.onEdit,
    required this.onDelete,
    required this.onStatusChange,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Event actions',
      icon: const Icon(Icons.more_horiz),
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: 0.9),
      ),
      onSelected: (value) {
        switch (value) {
          case 'edit':
            onEdit(activity);
          case 'start':
            onStatusChange(activity, ActivityStatus.inProgress);
          case 'complete':
            onStatusChange(activity, ActivityStatus.completed);
          case 'reopen':
            onStatusChange(activity, ActivityStatus.upcoming);
          case 'delete':
            onDelete(activity);
        }
      },
      itemBuilder:
          (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Edit')),
            if (activity.status == ActivityStatus.upcoming)
              const PopupMenuItem(value: 'start', child: Text('Start')),
            if (activity.status != ActivityStatus.completed)
              const PopupMenuItem(value: 'complete', child: Text('Complete')),
            if (activity.status == ActivityStatus.completed)
              const PopupMenuItem(value: 'reopen', child: Text('Reopen')),
            const PopupMenuDivider(),
            const PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
    );
  }
}

class _StatusActionBar extends StatelessWidget {
  final Activity activity;
  final ValueChanged<ActivityStatus> onStatusChange;

  const _StatusActionBar({
    required this.activity,
    required this.onStatusChange,
  });

  @override
  Widget build(BuildContext context) {
    final actions = <(ActivityStatus, IconData, String)>[
      if (activity.status != ActivityStatus.upcoming)
        (ActivityStatus.upcoming, Icons.undo, 'Reopen'),
      if (activity.status != ActivityStatus.inProgress)
        (ActivityStatus.inProgress, Icons.play_arrow, 'Start'),
      if (activity.status != ActivityStatus.completed)
        (ActivityStatus.completed, Icons.check, 'Complete'),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final action in actions)
          FilledButton.tonalIcon(
            onPressed: () => onStatusChange(action.$1),
            icon: Icon(action.$2),
            label: Text(action.$3),
          ),
      ],
    );
  }
}

class _ActivityEditorSheet extends StatefulWidget {
  final Activity? activity;

  const _ActivityEditorSheet({this.activity});

  @override
  State<_ActivityEditorSheet> createState() => _ActivityEditorSheetState();
}

class _ActivityEditorSheetState extends State<_ActivityEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _categoryController;
  late final TextEditingController _imageController;
  late DateTime _date;
  late ActivityStatus _status;
  late String _visibility;

  @override
  void initState() {
    super.initState();
    final activity = widget.activity;
    _titleController = TextEditingController(text: activity?.title ?? '');
    _descriptionController = TextEditingController(
      text: activity?.description ?? '',
    );
    _categoryController = TextEditingController(
      text: activity?.category ?? 'family',
    );
    _imageController = TextEditingController(text: activity?.imageUrl ?? '');
    _date = activity?.date ?? DateTime.now().add(const Duration(days: 1));
    _status = activity?.status ?? ActivityStatus.upcoming;
    _visibility = activity?.visibility ?? 'family';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _categoryController.dispose();
    _imageController.dispose();
    super.dispose();
  }

  void _applyTemplate(_ActivityTemplate template) {
    setState(() {
      if (_titleController.text.trim().isEmpty) {
        _titleController.text = template.title;
      }
      if (_descriptionController.text.trim().isEmpty) {
        _descriptionController.text = template.description;
      }
      _categoryController.text = template.category;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _date.hour,
        _date.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = DateTime(
        _date.year,
        _date.month,
        _date.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      Activity(
        id: widget.activity?.id,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _categoryController.text.trim().toLowerCase(),
        status: _status,
        imageUrl:
            _imageController.text.trim().isEmpty
                ? null
                : _imageController.text.trim(),
        date: _date,
        visibility: _visibility,
        createdByName: widget.activity?.createdByName ?? 'Family member',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottom + 20),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.activity == null ? 'New event' : 'Edit event',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              const _EditorLabel('Quick templates'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final template in _templates)
                    ActionChip(
                      avatar: Icon(template.icon, size: 18),
                      label: Text(template.label),
                      onPressed: () => _applyTemplate(template),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  prefixIcon: Icon(Icons.local_activity_outlined),
                ),
                validator:
                    (value) =>
                        value == null || value.trim().isEmpty
                            ? 'Title is required'
                            : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
                minLines: 1,
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _categoryController,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                validator:
                    (value) =>
                        value == null || value.trim().isEmpty
                            ? 'Category is required'
                            : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: Text(DateFormat('MMM d, yyyy').format(_date)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.schedule),
                      label: Text(DateFormat('h:mm a').format(_date)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const _EditorLabel('Status'),
              const SizedBox(height: 8),
              SegmentedButton<ActivityStatus>(
                segments: const [
                  ButtonSegment(
                    value: ActivityStatus.upcoming,
                    label: Text('Upcoming'),
                    icon: Icon(Icons.event_available_outlined),
                  ),
                  ButtonSegment(
                    value: ActivityStatus.inProgress,
                    label: Text('Progress'),
                    icon: Icon(Icons.play_arrow),
                  ),
                  ButtonSegment(
                    value: ActivityStatus.completed,
                    label: Text('Done'),
                    icon: Icon(Icons.check),
                  ),
                ],
                selected: {_status},
                onSelectionChanged:
                    (value) => setState(() => _status = value.first),
              ),
              const SizedBox(height: 14),
              const _EditorLabel('Visibility'),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'family',
                    label: Text('Family'),
                    icon: Icon(Icons.family_restroom),
                  ),
                  ButtonSegment(
                    value: 'public',
                    label: Text('Public'),
                    icon: Icon(Icons.public),
                  ),
                  ButtonSegment(
                    value: 'private',
                    label: Text('Private'),
                    icon: Icon(Icons.lock_outline),
                  ),
                ],
                selected: {_visibility},
                onSelectionChanged:
                    (value) => setState(() => _visibility = value.first),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _imageController,
                decoration: const InputDecoration(
                  labelText: 'Image URL optional',
                  prefixIcon: Icon(Icons.image_outlined),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save event'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivityTemplate {
  final String label;
  final String title;
  final String description;
  final String category;
  final IconData icon;

  const _ActivityTemplate({
    required this.label,
    required this.title,
    required this.description,
    required this.category,
    required this.icon,
  });
}

const _templates = [
  _ActivityTemplate(
    label: 'Trip',
    title: 'Trip with Family',
    description: 'Outdoor family event',
    category: 'trip',
    icon: Icons.hiking,
  ),
  _ActivityTemplate(
    label: 'Sport',
    title: 'Sport practice',
    description: 'Training, game or active time',
    category: 'sport',
    icon: Icons.sports_soccer,
  ),
  _ActivityTemplate(
    label: 'School',
    title: 'School event',
    description: 'Class, project or school plan',
    category: 'school',
    icon: Icons.school_outlined,
  ),
  _ActivityTemplate(
    label: 'Health',
    title: 'Health appointment',
    description: 'Doctor visit, medicine or check-up',
    category: 'medical',
    icon: Icons.health_and_safety_outlined,
  ),
];

class _EditorLabel extends StatelessWidget {
  final String text;

  const _EditorLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final ActivityStatus status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      ActivityStatus.upcoming => Colors.pink,
      ActivityStatus.inProgress => Colors.orange,
      ActivityStatus.completed => Colors.green,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _DateBadge extends StatelessWidget {
  final DateTime date;

  const _DateBadge({required this.date});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: Colors.amber.shade300,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            DateFormat('dd').format(date),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          ),
          Text(
            DateFormat('MMM').format(date).toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  final String text;

  const _MetaLine({required this.text});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(
        context,
      ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
    );
  }
}

class _CreatorAvatar extends StatelessWidget {
  final Activity activity;

  const _CreatorAvatar({required this.activity});

  @override
  Widget build(BuildContext context) {
    final avatarUrl = activity.creatorAvatarUrl;
    final initial =
        activity.createdByName.trim().isEmpty
            ? '?'
            : activity.createdByName.trim()[0].toUpperCase();
    return CircleAvatar(
      radius: 18,
      backgroundImage:
          avatarUrl == null || avatarUrl.isEmpty
              ? null
              : NetworkImage(avatarUrl),
      child: avatarUrl == null || avatarUrl.isEmpty ? Text(initial) : null,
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
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Column(
        children: [
          Icon(
            Icons.local_activity_outlined,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          const Text('No events here yet.'),
        ],
      ),
    );
  }
}
