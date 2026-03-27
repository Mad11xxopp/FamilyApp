import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/constants.dart';
import '../models/schedule_event.dart';
import '../services/role_service.dart';
import '../services/schedule_service.dart';
import '../services/sync_service.dart';
import '../l10n/app_localizations.dart';
import '../widgets/schedule_event_card.dart';
import '../widgets/service_scope.dart';
import 'add_edit_schedule_event_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Family Calendar Screen — offline-first with daily / weekly toggle
//
// Data flow:
//  1. On open → load events from LOCAL SQLite (instant).
//  2. Add / edit / delete → persist to SQLite immediately, update the
//     in-memory list optimistically so the UI never waits.
//  3. Every mutation bumps `updated_at` so SyncService can push deltas
//     when a network connection becomes available.
//  4. Pull-to-refresh re-reads from SQLite (+ triggers a background sync
//     attempt when SyncService is implemented).
// ─────────────────────────────────────────────────────────────────────────────

enum _ViewMode { daily, weekly }

class FamilyCalendarScreen extends StatefulWidget {
  const FamilyCalendarScreen({super.key});

  @override
  State<FamilyCalendarScreen> createState() => _FamilyCalendarScreenState();
}

class _FamilyCalendarScreenState extends State<FamilyCalendarScreen> {
  late ScheduleService _service;
  late SyncService _sync;
  late RoleService _roles;

  List<ScheduleEvent> _events = [];
  bool _loading = true;
  String? _error;
  DateTime _selectedDate = DateTime.now();
  _ViewMode _viewMode = _ViewMode.daily;

  /// Number of local mutations that have not been synced yet.
  int _pendingChanges = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locator = ServiceScope.of(context);
    _service = locator.scheduleService;
    _sync = locator.sync;
    _roles = locator.roles;
    _loadEvents();
  }

  // ─── Role-based permissions ────────────────────────────────────────────────

  /// Parent and Family Administrator can create new events.
  bool get _canAdd =>
      _roles.currentRole == FamilyRole.parent ||
      _roles.currentRole == FamilyRole.familyAdmin;

  /// Only Parent and Family Administrator can delete events.
  bool get _canDelete => _canAdd;

  /// Parent/FamilyAdmin can edit any event; Caregiver can edit only events
  /// they are assigned to (by participant name); Child cannot edit.
  bool _canEditEvent(ScheduleEvent event) {
    final role = _roles.currentRole;
    if (role == FamilyRole.parent || role == FamilyRole.familyAdmin) {
      return true;
    }
    if (role == FamilyRole.caregiver) {
      return _isAssignedToEvent(event);
    }
    return false;
  }

  /// Returns true when the current member's name appears in the event's
  /// participant list (case-insensitive).
  bool _isAssignedToEvent(ScheduleEvent event) {
    final memberName = _roles.currentMember?.name;
    if (memberName == null) return false;
    final names = _eventParticipants(event);
    return names.any((n) => n.toLowerCase() == memberName.toLowerCase());
  }

  /// Extracts participant names from both legacy [childName] and [participants].
  List<String> _eventParticipants(ScheduleEvent event) {
    final raw = <String>[];
    if (event.participants != null && event.participants!.isNotEmpty) {
      raw.addAll(event.participants!.split(','));
    } else if (event.childName != null && event.childName!.isNotEmpty) {
      raw.addAll(event.childName!.split(','));
    }
    return raw.map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }

  // ─── Date helpers ──────────────────────────────────────────────────────────

  /// The first day of the week (Monday) that contains [_selectedDate].
  DateTime get _weekStart {
    final weekday = _selectedDate.weekday; // Mon = 1
    return DateTime(_selectedDate.year, _selectedDate.month,
        _selectedDate.day - (weekday - 1));
  }

  DateTime get _weekEnd => _weekStart.add(const Duration(days: 6));

  // ─── Data loading (always from local SQLite) ───────────────────────────────

  Future<void> _loadEvents() async {
    setState(() {
      _loading = _events.isEmpty; // only show spinner on first load
      _error = null;
    });
    try {
      final List<ScheduleEvent> events;
      if (_viewMode == _ViewMode.daily) {
        events = await _service.getEventsByDate(_selectedDate);
      } else {
        events = await _service.getEventsByDateRange(_weekStart, _weekEnd);
      }
      if (mounted) setState(() { _events = events; _loading = false; });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Could not read local events.';
          _loading = false;
        });
      }
    }
  }

  /// Pull-to-refresh: reload from SQLite and attempt a background sync.
  Future<void> _refreshEvents() async {
    _trySync();
    await _loadEvents();
  }

  /// Fire-and-forget background sync attempt.
  void _trySync() async {
    try {
      await _sync.sync();
      if (mounted) setState(() => _pendingChanges = 0);
    } catch (_) {
      // Offline — changes stay queued locally, nothing to show the user.
    }
  }

  // ─── View mode ─────────────────────────────────────────────────────────────

  void _toggleViewMode() {
    setState(() {
      _viewMode =
          _viewMode == _ViewMode.daily ? _ViewMode.weekly : _ViewMode.daily;
    });
    _loadEvents();
  }

  // ─── Date navigation ──────────────────────────────────────────────────────

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _selectedDate) {
      _selectedDate = picked;
      _loadEvents();
    }
  }

  void _shiftDate(int offset) {
    final days = _viewMode == _ViewMode.weekly ? offset * 7 : offset;
    _selectedDate = _selectedDate.add(Duration(days: days));
    _loadEvents();
  }

  // ─── Add / Edit (optimistic, offline-safe) ─────────────────────────────────

  Future<void> _openEventForm({ScheduleEvent? existing}) async {
    final result = await Navigator.push<ScheduleEvent>(
      context,
      MaterialPageRoute(
        builder: (_) => AddEditScheduleEventScreen(
          event: existing,
          initialDate: _selectedDate,
        ),
      ),
    );
    if (result == null) return;

    // ── Optimistic UI update ──
    setState(() {
      if (existing != null) {
        final idx = _events.indexWhere((e) => e.id == existing.id);
        if (idx != -1) {
          _events[idx] = result;
        }
      } else {
        _events.add(result);
        _events.sort(_compareEvents);
      }
    });

    // ── Persist to local SQLite ──
    try {
      if (existing != null) {
        await _service.updateEvent(result);
      } else {
        final newId = await _service.addEvent(result);
        if (mounted) {
          setState(() {
            final idx = _events.indexOf(result);
            if (idx != -1) {
              _events[idx] = result.copyWith(id: newId);
            }
          });
        }
      }
      _bumpPending();
    } catch (_) {
      if (mounted) {
        _loadEvents();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.couldNotSaveEvent)),
        );
      }
    }
  }

  // ─── Delete (optimistic, offline-safe) ─────────────────────────────────────

  Future<void> _confirmDelete(ScheduleEvent event) async {
    final l = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteEvent),
        content: Text(l.deleteEventConfirm(event.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final removedIndex = _events.indexWhere((e) => e.id == event.id);
    setState(() => _events.removeWhere((e) => e.id == event.id));

    try {
      await _service.deleteEvent(event.id!);
      _bumpPending();
    } catch (_) {
      if (mounted) {
        setState(() => _events.insert(removedIndex, event));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.couldNotDeleteEvent)),
        );
      }
    }
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────

  void _bumpPending() {
    if (mounted) setState(() => _pendingChanges++);
  }

  static int _compareEvents(ScheduleEvent a, ScheduleEvent b) {
    final cmp = a.date.compareTo(b.date);
    if (cmp != 0) return cmp;
    return (a.time ?? '').compareTo(b.time ?? '');
  }

  /// Group a flat event list by date, preserving order.
  Map<DateTime, List<ScheduleEvent>> _groupByDate(List<ScheduleEvent> events) {
    final map = <DateTime, List<ScheduleEvent>>{};
    for (final e in events) {
      final key = DateTime(e.date.year, e.date.month, e.date.day);
      map.putIfAbsent(key, () => []).add(e);
    }
    return map;
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.familyCalendar),
        actions: [
          // ── View mode toggle ──
          IconButton(
            icon: Icon(_viewMode == _ViewMode.daily
                ? Icons.view_week
                : Icons.view_day),
            tooltip: _viewMode == _ViewMode.daily
                ? AppLocalizations.of(context)!.switchToWeekly
                : AppLocalizations.of(context)!.switchToDaily,
            onPressed: _toggleViewMode,
          ),
          if (_pendingChanges > 0)
            Tooltip(
              message: AppLocalizations.of(context)!.unsyncChanges(_pendingChanges),
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Badge(
                  label: Text('$_pendingChanges'),
                  child: IconButton(
                    icon: const Icon(Icons.sync),
                    onPressed: _trySync,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          _DateBar(
            date: _selectedDate,
            viewMode: _viewMode,
            weekStart: _weekStart,
            weekEnd: _weekEnd,
            onTap: _pickDate,
            onPrevious: () => _shiftDate(-1),
            onNext: () => _shiftDate(1),
          ),
          const Divider(height: 1),
          Expanded(child: _buildBody()),
        ],
      ),
      floatingActionButton: _canAdd
          ? FloatingActionButton.extended(
              onPressed: () => _openEventForm(),
              icon: const Icon(Icons.add),
              label: Text(AppLocalizations.of(context)!.event),
            )
          : null,
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _ErrorView(message: _error!, onRetry: _loadEvents);
    }
    if (_events.isEmpty) {
      return _EmptyStateView(isWeekly: _viewMode == _ViewMode.weekly);
    }

    if (_viewMode == _ViewMode.daily) {
      return _buildDailyList();
    }
    return _buildWeeklyList();
  }

  Widget _buildDailyList() {
    return RefreshIndicator(
      onRefresh: _refreshEvents,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        itemCount: _events.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, index) {
          final event = _events[index];
          return ScheduleEventCard(
            event: event,
            onEdit: _canEditEvent(event)
                ? () => _openEventForm(existing: event)
                : null,
            onDelete: _canDelete ? () => _confirmDelete(event) : null,
          );
        },
      ),
    );
  }

  Widget _buildWeeklyList() {
    final grouped = _groupByDate(_events);
    final sortedDates = grouped.keys.toList()..sort();

    return RefreshIndicator(
      onRefresh: _refreshEvents,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        itemCount: sortedDates.length,
        itemBuilder: (context, sectionIndex) {
          final date = sortedDates[sectionIndex];
          final dayEvents = grouped[date]!;
          final theme = Theme.of(context);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (sectionIndex > 0) const SizedBox(height: 16),
              // ── Day header ──
              _DaySectionHeader(date: date),
              const SizedBox(height: 8),
              // ── Events for this day ──
              ...dayEvents.map((event) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ScheduleEventCard(
                      event: event,
                      onEdit: _canEditEvent(event)
                          ? () => _openEventForm(existing: event)
                          : null,
                      onDelete:
                          _canDelete ? () => _confirmDelete(event) : null,
                    ),
                  )),
            ],
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Day section header (used in weekly view)
// ─────────────────────────────────────────────────────────────────────────────

class _DaySectionHeader extends StatelessWidget {
  const _DaySectionHeader({required this.date});

  final DateTime date;

  bool get _isToday {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final label = DateFormat.MMMEd().format(date);
    final l = AppLocalizations.of(context)!;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _isToday
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        _isToday ? l.todayDateLabel(label) : label,
        style: theme.textTheme.labelLarge?.copyWith(
          color: _isToday
              ? colorScheme.onPrimaryContainer
              : colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Date navigation bar
// ─────────────────────────────────────────────────────────────────────────────

class _DateBar extends StatelessWidget {
  const _DateBar({
    required this.date,
    required this.viewMode,
    required this.weekStart,
    required this.weekEnd,
    required this.onTap,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime date;
  final _ViewMode viewMode;
  final DateTime weekStart;
  final DateTime weekEnd;
  final VoidCallback onTap;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  bool get _isToday {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  String _label(AppLocalizations l) {
    if (viewMode == _ViewMode.weekly) {
      final start = DateFormat.MMMd().format(weekStart);
      final end = DateFormat.MMMd().format(weekEnd);
      return '$start – $end';
    }
    return _isToday
        ? l.todayDateLabel(DateFormat.yMMMEd().format(date))
        : DateFormat.yMMMEd().format(date);
  }

  String _previousTooltip(AppLocalizations l) =>
      viewMode == _ViewMode.weekly ? l.previousWeek : l.previousDay;

  String _nextTooltip(AppLocalizations l) =>
      viewMode == _ViewMode.weekly ? l.nextWeek : l.nextDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: onPrevious,
            tooltip: _previousTooltip(l),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _label(l),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: onNext,
            tooltip: _nextTooltip(l),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Empty state
// ─────────────────────────────────────────────────────────────────────────────

class _EmptyStateView extends StatelessWidget {
  const _EmptyStateView({this.isWeekly = false});

  final bool isWeekly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final period = isWeekly ? 'this week' : 'this day';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_available,
                size: 64, color: theme.colorScheme.primary.withValues(alpha: 0.4)),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context)!.noEventsForPeriod(period),
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context)!.tapAddFamilyEvent,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Error state
// ─────────────────────────────────────────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 56, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(AppLocalizations.of(context)!.retry),
            ),
          ],
        ),
      ),
    );
  }
}
