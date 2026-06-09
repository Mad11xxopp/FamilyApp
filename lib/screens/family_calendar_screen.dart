import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../core/constants.dart';
import '../models/family_member.dart';
import '../models/schedule_event.dart';
import '../services/role_service.dart';
import '../services/schedule_service.dart';
import '../services/sync_service.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/service_scope.dart';

class FamilyCalendarScreen extends StatefulWidget {
  const FamilyCalendarScreen({super.key});

  @override
  State<FamilyCalendarScreen> createState() => _FamilyCalendarScreenState();
}

class _FamilyCalendarScreenState extends State<FamilyCalendarScreen> {
  late ScheduleService _service;
  late SyncService _sync;
  late RoleService _roles;

  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  final Map<DateTime, List<ScheduleEvent>> _eventsByDay = {};
  bool _loading = true;
  bool _syncing = false;
  int _pendingChanges = 0;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locator = ServiceScope.of(context);
    _service = locator.scheduleService;
    _sync = locator.sync;
    _roles = locator.roles;
    _loadMonth();
  }

  FamilyMember? get _member => _roles.currentMember;

  bool get _canAdd => _member != null && _roles.can(Permission.viewSchedule);

  bool _canChange(ScheduleEvent event) {
    final role = _roles.currentRole;
    if (role == FamilyRole.familyAdmin || role == FamilyRole.parent) {
      return true;
    }
    final author = _authorFor(event);
    return author != null &&
        _member != null &&
        author.toLowerCase() == _member!.name.toLowerCase();
  }

  Future<void> _loadMonth() async {
    setState(() {
      _loading = _eventsByDay.isEmpty;
      _error = null;
    });
    try {
      final events = await _service.getEventsByMonth(
        _focusedDay.year,
        _focusedDay.month,
      );
      final grouped = <DateTime, List<ScheduleEvent>>{};
      for (final event in events) {
        grouped.putIfAbsent(_dayKey(event.date), () => []).add(event);
      }
      for (final dayEvents in grouped.values) {
        dayEvents.sort(_compareEvents);
      }
      if (!mounted) return;
      setState(() {
        _eventsByDay
          ..clear()
          ..addAll(grouped);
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

  Future<void> _refresh() async {
    await _trySync();
    await _loadMonth();
  }

  Future<void> _trySync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      await _sync.sync();
      if (mounted) setState(() => _pendingChanges = 0);
    } catch (_) {
      // Offline changes stay in SQLite + sync_queue.
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _openPlanDialog({ScheduleEvent? event}) async {
    final result = await showDialog<ScheduleEvent>(
      context: context,
      builder:
          (_) => _PlanDialog(
            event: event,
            initialDate: event?.date ?? _selectedDay,
            member: _member,
          ),
    );
    if (result == null) return;

    try {
      if (event == null) {
        final id = await _service.addEvent(result);
        _selectedDay = _dayKey(result.date);
        _focusedDay = DateTime(result.date.year, result.date.month);
        _pendingChanges++;
        await _loadMonth();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('План добавлен: ${result.title}')),
        );
        final saved = result.copyWith(id: id);
        _replaceInMemory(saved);
      } else {
        await _service.updateEvent(result);
        _selectedDay = _dayKey(result.date);
        _focusedDay = DateTime(result.date.year, result.date.month);
        _pendingChanges++;
        await _loadMonth();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Не удалось сохранить план: $e')));
    }
  }

  Future<void> _deletePlan(ScheduleEvent event) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: const Text('Удалить план?'),
            content: Text(event.title),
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
    if (confirmed != true || event.id == null) return;

    try {
      await _service.deleteEvent(event.id!);
      _pendingChanges++;
      await _loadMonth();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Не удалось удалить план: $e')));
    }
  }

  void _replaceInMemory(ScheduleEvent event) {
    final key = _dayKey(event.date);
    final dayEvents = List<ScheduleEvent>.from(_eventsByDay[key] ?? const []);
    final index = dayEvents.indexWhere((item) => item.id == event.id);
    if (index >= 0) {
      dayEvents[index] = event;
    } else {
      dayEvents.add(event);
    }
    dayEvents.sort(_compareEvents);
    setState(() => _eventsByDay[key] = dayEvents);
  }

  List<ScheduleEvent> _eventsForDay(DateTime day) {
    return _eventsByDay[_dayKey(day)] ?? const [];
  }

  List<ScheduleEvent> get _selectedEvents => _eventsForDay(_selectedDay);

  static DateTime _dayKey(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static int _compareEvents(ScheduleEvent a, ScheduleEvent b) {
    final time = (a.time ?? '99:99').compareTo(b.time ?? '99:99');
    if (time != 0) return time;
    return a.title.compareTo(b.title);
  }

  String? _authorFor(ScheduleEvent event) {
    final names = _participantNames(event);
    if (names.isNotEmpty) return names.first;
    return null;
  }

  List<String> _participantNames(ScheduleEvent event) {
    final raw =
        event.participants?.trim().isNotEmpty == true
            ? event.participants!
            : (event.childName ?? '');
    return raw
        .split(',')
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final monthLabel = DateFormat.yMMMM().format(_focusedDay);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shared Family Calendar'),
        actions: [
          if (_pendingChanges > 0)
            IconButton(
              tooltip: 'Sync pending changes',
              onPressed: _syncing ? null : _trySync,
              icon:
                  _syncing
                      ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : Badge(
                        label: Text('$_pendingChanges'),
                        child: const Icon(Icons.sync),
                      ),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
          const GlobalAppBarActions(),
        ],
      ),
      floatingActionButton:
          _canAdd
              ? FloatingActionButton.extended(
                onPressed: () => _openPlanDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Add plan'),
              )
              : null,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
          children: [
            _CalendarHeader(label: monthLabel),
            const SizedBox(height: 8),
            if (_loading)
              const SizedBox(
                height: 440,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _ErrorState(message: _error!, onRetry: _loadMonth)
            else
              TableCalendar<ScheduleEvent>(
                firstDay: DateTime(2020),
                lastDay: DateTime(2100),
                focusedDay: _focusedDay,
                calendarFormat: CalendarFormat.month,
                availableCalendarFormats: const {CalendarFormat.month: 'Month'},
                startingDayOfWeek: StartingDayOfWeek.monday,
                rowHeight: 84,
                daysOfWeekHeight: 28,
                selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                eventLoader: _eventsForDay,
                onDaySelected: (selectedDay, focusedDay) {
                  setState(() {
                    _selectedDay = _dayKey(selectedDay);
                    _focusedDay = focusedDay;
                  });
                },
                onPageChanged: (focusedDay) {
                  _focusedDay = focusedDay;
                  _selectedDay = DateTime(focusedDay.year, focusedDay.month);
                  _loadMonth();
                },
                headerVisible: false,
                calendarStyle: const CalendarStyle(outsideDaysVisible: true),
                daysOfWeekStyle: DaysOfWeekStyle(
                  weekdayStyle: Theme.of(context).textTheme.labelMedium!,
                  weekendStyle: Theme.of(
                    context,
                  ).textTheme.labelMedium!.copyWith(color: Colors.red.shade600),
                ),
                calendarBuilders: CalendarBuilders<ScheduleEvent>(
                  markerBuilder: (_, __, ___) => const SizedBox.shrink(),
                  defaultBuilder:
                      (context, day, focusedDay) =>
                          _MonthDayCell(day: day, events: _eventsForDay(day)),
                  todayBuilder:
                      (context, day, focusedDay) => _MonthDayCell(
                        day: day,
                        events: _eventsForDay(day),
                        isToday: true,
                      ),
                  selectedBuilder:
                      (context, day, focusedDay) => _MonthDayCell(
                        day: day,
                        events: _eventsForDay(day),
                        isSelected: true,
                      ),
                  outsideBuilder:
                      (context, day, focusedDay) => _MonthDayCell(
                        day: day,
                        events: _eventsForDay(day),
                        isOutside: true,
                      ),
                ),
              ),
            const SizedBox(height: 16),
            _SelectedDayPanel(
              date: _selectedDay,
              events: _selectedEvents,
              authorFor: _authorFor,
              canChange: _canChange,
              onEdit: (event) => _openPlanDialog(event: event),
              onDelete: _deletePlan,
            ),
          ],
        ),
      ),
    );
  }
}

class _CalendarHeader extends StatelessWidget {
  final String label;

  const _CalendarHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        const Icon(Icons.groups_2_outlined),
        const SizedBox(width: 6),
        Text('Family shared', style: Theme.of(context).textTheme.labelLarge),
      ],
    );
  }
}

class _MonthDayCell extends StatelessWidget {
  final DateTime day;
  final List<ScheduleEvent> events;
  final bool isToday;
  final bool isSelected;
  final bool isOutside;

  const _MonthDayCell({
    required this.day,
    required this.events,
    this.isToday = false,
    this.isSelected = false,
    this.isOutside = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final borderColor =
        isSelected
            ? scheme.primary
            : isToday
            ? Colors.orange
            : scheme.outlineVariant.withValues(alpha: 0.5);
    final visibleEvents = events.take(3).toList();

    return Container(
      margin: const EdgeInsets.all(1),
      padding: const EdgeInsets.fromLTRB(4, 3, 4, 3),
      decoration: BoxDecoration(
        color:
            isSelected
                ? scheme.primaryContainer.withValues(alpha: 0.55)
                : isToday
                ? Colors.orange.withValues(alpha: 0.08)
                : scheme.surface,
        border: Border.all(color: borderColor, width: isSelected ? 1.4 : 0.8),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${day.day}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color:
                    isOutside
                        ? scheme.onSurfaceVariant.withValues(alpha: 0.45)
                        : isSelected
                        ? scheme.primary
                        : null,
              ),
            ),
          ),
          const SizedBox(height: 2),
          ...visibleEvents.map((event) => _TinyEventLabel(event: event)),
          if (events.length > visibleEvents.length)
            Text(
              '+${events.length - visibleEvents.length}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

class _TinyEventLabel extends StatelessWidget {
  final ScheduleEvent event;

  const _TinyEventLabel({required this.event});

  @override
  Widget build(BuildContext context) {
    final color = _categoryColor(event.category);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 13,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            child: Text(
              event.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectedDayPanel extends StatelessWidget {
  final DateTime date;
  final List<ScheduleEvent> events;
  final String? Function(ScheduleEvent event) authorFor;
  final bool Function(ScheduleEvent event) canChange;
  final ValueChanged<ScheduleEvent> onEdit;
  final ValueChanged<ScheduleEvent> onDelete;

  const _SelectedDayPanel({
    required this.date,
    required this.events,
    required this.authorFor,
    required this.canChange,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          DateFormat.yMMMMd().format(date),
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (events.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text('No plans for this day yet.'),
            ),
          )
        else
          ...events.map(
            (event) => _PlanCard(
              event: event,
              author: authorFor(event),
              canChange: canChange(event),
              onEdit: () => onEdit(event),
              onDelete: () => onDelete(event),
            ),
          ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  final ScheduleEvent event;
  final String? author;
  final bool canChange;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _PlanCard({
    required this.event,
    required this.author,
    required this.canChange,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final color = _categoryColor(event.category);
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 4,
              height: 54,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _InfoChip(
                        icon: Icons.schedule_outlined,
                        label:
                            event.time?.isNotEmpty == true
                                ? event.time!
                                : 'All day',
                      ),
                      if (author != null)
                        _InfoChip(icon: Icons.person_outline, label: author!),
                      _InfoChip(
                        icon: Icons.label_outline,
                        label: event.category ?? 'other',
                      ),
                    ],
                  ),
                  if (event.description?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 8),
                    Text(
                      event.description!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (canChange)
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
                },
                itemBuilder:
                    (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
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

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14),
          const SizedBox(width: 4),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _PlanDialog extends StatefulWidget {
  final ScheduleEvent? event;
  final DateTime initialDate;
  final FamilyMember? member;

  const _PlanDialog({
    required this.initialDate,
    required this.member,
    this.event,
  });

  @override
  State<_PlanDialog> createState() => _PlanDialogState();
}

class _PlanDialogState extends State<_PlanDialog> {
  late final TextEditingController _title;
  late final TextEditingController _description;
  late DateTime _date;
  TimeOfDay? _time;
  String _category = 'family';
  bool _allDay = true;

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    _title = TextEditingController(text: event?.title ?? '');
    _description = TextEditingController(text: event?.description ?? '');
    _date = event?.date ?? widget.initialDate;
    _time = _parseTime(event?.time);
    _allDay = event?.time?.trim().isNotEmpty != true;
    _category = event?.category ?? 'family';
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay.now(),
    );
    if (picked != null) {
      setState(() {
        _time = picked;
        _allDay = false;
      });
    }
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    final author = _author;
    final existing = widget.event;
    final time = _allDay || _time == null ? null : _formatTime(_time!);

    Navigator.pop(
      context,
      ScheduleEvent(
        id: existing?.id,
        title: title,
        description:
            _description.text.trim().isEmpty ? null : _description.text.trim(),
        date: _date,
        time: time,
        participants:
            existing?.participants?.trim().isNotEmpty == true
                ? existing!.participants
                : author,
        childName:
            existing?.childName?.trim().isNotEmpty == true
                ? existing!.childName
                : author,
        category: _category,
        familyId: existing?.familyId ?? widget.member?.familyId,
        createdAt: existing?.createdAt,
      ),
    );
  }

  String get _author => widget.member?.name ?? 'Family member';

  TimeOfDay? _parseTime(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parts = raw.split(':');
    if (parts.length < 2) return null;
    return TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 0,
      minute: int.tryParse(parts[1]) ?? 0,
    );
  }

  String _formatTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.event == null ? 'Add family plan' : 'Edit plan'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _title,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Plan title',
                hintText: '10 June diploma defense',
              ),
              onSubmitted: (_) => _save(),
            ),
            TextField(
              controller: _description,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_month_outlined),
              title: Text(DateFormat.yMMMMd().format(_date)),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: _pickDate,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _allDay,
              onChanged: (value) => setState(() => _allDay = value),
              title: const Text('All day'),
            ),
            if (!_allDay)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule_outlined),
                title: Text(
                  _time == null ? 'Set time' : _time!.format(context),
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: _pickTime,
              ),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items:
                  ScheduleEvent.categories
                      .map(
                        (category) => DropdownMenuItem(
                          value: category,
                          child: Text(category),
                        ),
                      )
                      .toList(),
              onChanged:
                  (value) => setState(() => _category = value ?? 'family'),
            ),
            const SizedBox(height: 12),
            _InfoChip(icon: Icons.person_outline, label: _author),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Icon(Icons.error_outline, color: Colors.red),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 10),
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

Color _categoryColor(String? category) {
  switch (category) {
    case 'school':
      return Colors.blue;
    case 'sport':
      return Colors.green;
    case 'medical':
      return Colors.red;
    case 'shopping':
      return Colors.purple;
    case 'family':
      return Colors.orange;
    default:
      return Colors.teal;
  }
}
