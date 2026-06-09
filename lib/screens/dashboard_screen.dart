import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../models/child.dart';
import '../models/chore.dart';
import '../models/expense.dart';
import '../models/family_finance.dart';
import '../models/pickup_route.dart';
import '../models/schedule_event.dart';
import '../models/health_record.dart';
import '../l10n/app_localizations.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/service_scope.dart';
import 'allowance_screen.dart';
import 'family_calendar_screen.dart';
import 'tasks_screen.dart';
import 'shopping_list_screen.dart';
import 'health_screen.dart';
import 'child_profile_screen.dart';
import 'documents_screen.dart';
import 'logistics_page.dart';
import 'money_hub_screen.dart';

/// Unified family dashboard that aggregates schedule, budget, health, and
/// quick-navigation into one scrollable view.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _loading = true;
  String? _error;

  List<ScheduleEvent> _upcomingEvents = [];
  List<Expense> _monthExpenses = [];
  double _monthlyBudgetLimit = 0;
  FamilyFinanceSummary? _familyFinance;
  List<Child> _children = [];
  List<Chore> _openChores = [];
  List<PickupRoute> _activeRoutes = [];
  Map<int, Map<HealthRecordType, int>> _healthCounts = {};
  int _emergencyContactsCount = 0;
  int _pendingLocalChanges = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadAll();
  }

  Future<void> _loadAll() async {
    try {
      final locator = ServiceScope.of(context);
      final roles = locator.roles;
      final canViewBudget = roles.can(Permission.viewBudget);

      final events = await locator.scheduleService.getUpcomingEvents(limit: 5);
      final budgetData =
          canViewBudget ? await locator.budgetService.loadAll() : null;
      final financeData =
          canViewBudget
              ? await locator.familyFinanceService.loadSummary()
              : null;
      final healthData = await locator.healthService.loadDashboard();
      final chores =
          roles.can(Permission.viewChores)
              ? await locator.choreService.getIncompleteChores()
              : <Chore>[];
      final routes =
          roles.can(Permission.viewPickupRoutes)
              ? await locator.pickupRouteService.getRoutes()
              : <PickupRoute>[];
      final contacts =
          roles.can(Permission.viewEmergencyContacts)
              ? await locator.emergencyContactService.getContacts()
              : const [];
      final syncQueueCount = await locator.syncQueueDao.pendingCount();
      final healthPendingCount = await locator.healthService.pendingSyncCount();
      final budgetPendingCount = budgetData?.pendingSyncCount ?? 0;

      if (!mounted) return;
      setState(() {
        _upcomingEvents = events;
        _familyFinance = financeData;
        _monthExpenses =
            financeData == null
                ? budgetData?.currentMonthExpenses ?? []
                : _currentMonthExpenses(financeData.expenses);
        _monthlyBudgetLimit =
            financeData?.currentBalance ?? budgetData?.monthlyBudgetLimit ?? 0;
        _children = healthData.children;
        _openChores = chores.where((chore) => !chore.isCompleted).toList();
        _activeRoutes = routes.where((route) => route.isActive).toList();
        _healthCounts = healthData.recordCounts;
        _emergencyContactsCount = contacts.length;
        _pendingLocalChanges =
            syncQueueCount + healthPendingCount + budgetPendingCount;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  double get _expenseMonthTotal =>
      _monthExpenses.fold(0.0, (sum, e) => sum + e.amount);

  double get _monthTotal =>
      _familyFinance == null ? _expenseMonthTotal : _familyBalance;

  double get _budgetUsage =>
      _familyBalance > 0 ? _financePlannedTotal / _familyBalance : 0;

  double get _familyBalance =>
      _familyFinance?.currentBalance ?? _monthlyBudgetLimit;

  double get _financePlannedTotal {
    final forecast = _familyFinance?.forecast;
    if (forecast != null) {
      return forecast.plannedExpenses + forecast.recurringExpenses;
    }
    return _monthTotal;
  }

  double get _financeProjectedBalance =>
      _familyFinance?.forecast.projectedBalance ??
      (_familyBalance - _monthTotal);

  int get _totalHealthRecords => _healthCounts.values.fold<int>(
    0,
    (sum, counts) => sum + counts.values.fold<int>(0, (s, count) => s + count),
  );

  List<_DayTimelineItem> get _dayTimelineItems {
    final now = DateTime.now();
    final todayItems = <_DayTimelineItem>[];

    for (final event in _upcomingEvents.where(
      (event) => _isSameDay(event.date, now),
    )) {
      final eventDateTime = _eventDateTime(event);
      final responsible = _responsibleLabel(event);
      todayItems.add(
        _DayTimelineItem(
          timeLabel: _timeLabel(eventDateTime),
          sortTime: eventDateTime,
          title: event.title,
          detail: [
            if (event.childName?.trim().isNotEmpty == true)
              event.childName!.trim(),
            if (responsible != null) 'ответственный: $responsible',
          ].join(' · '),
          icon: _iconForCategory(event.category),
          color: _colorForCategory(event.category),
          actionLabel: 'Календарь',
          onTap: () => _push(const FamilyCalendarScreen()),
          isRisk: responsible == null && event.category != 'shopping',
        ),
      );
    }

    for (final chore in _openChores.where(_isChoreDueToday).take(1)) {
      final due = _choreDueDate(chore);
      final childName = _childNameById(chore.assignedToId);
      final isOverdue = due != null && _dateOnly(due).isBefore(_dateOnly(now));
      todayItems.add(
        _DayTimelineItem(
          timeLabel: due == null ? 'Задача' : _dayTimeLabel(due),
          sortTime: due ?? DateTime(now.year, now.month, now.day, 20),
          title: chore.title,
          detail: [
            if (childName != null) childName,
            if (chore.rewardAmount > 0)
              'награда ${_formatAmount(chore.rewardAmount)}',
            if (chore.proofPending) 'ожидает проверки',
          ].join(' · '),
          icon: chore.proofPending ? Icons.fact_check_outlined : Icons.task_alt,
          color: isOverdue ? Colors.red : Colors.indigo,
          actionLabel: isOverdue ? 'Закрыть' : 'Задачи',
          onTap: () => _push(const TasksScreen()),
          isRisk: isOverdue || chore.assignedToId == null || chore.proofPending,
        ),
      );
    }

    for (final route in _activeRoutes.where(_isRouteRelevantToday).take(3)) {
      final departure = _routeDeparture(route);
      final childName = _childNameById(route.childId);
      final needsDriver = route.driverName?.trim().isEmpty ?? true;
      todayItems.add(
        _DayTimelineItem(
          timeLabel: departure == null ? 'Маршрут' : _timeLabel(departure),
          sortTime: departure ?? DateTime(now.year, now.month, now.day, 15),
          title: route.title,
          detail: [
            if (childName != null) childName,
            '${route.pickupLocation} → ${route.dropoffLocation}',
            needsDriver
                ? 'нужно назначить водителя'
                : 'водитель: ${route.driverName!.trim()}',
          ].join(' · '),
          icon: Icons.route_outlined,
          color: needsDriver ? Colors.orange : Colors.blue,
          actionLabel: needsDriver ? 'Назначить' : 'Маршрут',
          onTap: () => _push(const LogisticsPage()),
          isRisk: needsDriver,
        ),
      );
    }

    for (final child in _children
        .where((child) => child.medications.isNotEmpty)
        .take(2)) {
      todayItems.add(
        _DayTimelineItem(
          timeLabel: 'Здоровье',
          sortTime: DateTime(now.year, now.month, now.day, 12),
          title: 'Контроль лекарств',
          detail: '${child.name}: ${child.medications.take(2).join(', ')}',
          icon: Icons.medication_outlined,
          color: Colors.red,
          actionLabel: 'Медкарта',
          onTap: () => _push(ChildProfileScreen(child: child)),
        ),
      );
    }

    todayItems.sort((a, b) => a.sortTime.compareTo(b.sortTime));
    return todayItems.take(4).toList();
  }

  List<_DayRiskItem> get _dayRisks {
    final now = DateTime.now();
    final risks = <_DayRiskItem>[];
    final overdueChores =
        _openChores.where((chore) {
          final due = _choreDueDate(chore);
          return due != null && _dateOnly(due).isBefore(_dateOnly(now));
        }).length;
    final unassignedChores =
        _openChores.where((chore) => chore.assignedToId == null).length;
    final unassignedRoutes =
        _activeRoutes
            .where((route) => route.driverName?.trim().isEmpty ?? true)
            .length;

    if (overdueChores > 0) {
      risks.add(
        _DayRiskItem(
          icon: Icons.warning_amber_rounded,
          text: '$overdueChores просроченных задач',
          color: Colors.red,
        ),
      );
    }
    if (unassignedRoutes > 0) {
      risks.add(
        _DayRiskItem(
          icon: Icons.person_search_outlined,
          text: '$unassignedRoutes маршрутов без водителя',
          color: Colors.orange,
        ),
      );
    }
    if (unassignedChores > 0) {
      risks.add(
        _DayRiskItem(
          icon: Icons.assignment_ind_outlined,
          text: '$unassignedChores задач без исполнителя',
          color: Colors.indigo,
        ),
      );
    }
    if (_emergencyContactsCount == 0 && _children.isNotEmpty) {
      risks.add(
        _DayRiskItem(
          icon: Icons.contact_emergency_outlined,
          text: 'нет экстренных контактов',
          color: Colors.deepOrange,
        ),
      );
    }
    if (_financeProjectedBalance < 0) {
      risks.add(
        _DayRiskItem(
          icon: Icons.account_balance_wallet_outlined,
          text: 'бюджет уходит в минус',
          color: Colors.red,
        ),
      );
    }
    if (_pendingLocalChanges > 0) {
      risks.add(
        _DayRiskItem(
          icon: Icons.sync_problem_outlined,
          text: '$_pendingLocalChanges изменений ждут sync',
          color: Colors.teal,
        ),
      );
    }

    return risks.take(4).toList();
  }

  int get _todayEventsCount {
    final now = DateTime.now();
    return _upcomingEvents.where((event) => _isSameDay(event.date, now)).length;
  }

  int get _todayChoresCount => _openChores.where(_isChoreDueToday).length;

  int get _todayRoutesCount =>
      _activeRoutes.where(_isRouteRelevantToday).length;

  IconData _iconForCategory(String? category) {
    switch (category) {
      case 'school':
        return Icons.school;
      case 'medical':
        return Icons.medical_services;
      case 'shopping':
        return Icons.shopping_cart;
      case 'sport':
        return Icons.sports_soccer;
      case 'family':
        return Icons.family_restroom;
      default:
        return Icons.event;
    }
  }

  Color _colorForCategory(String? category) {
    switch (category) {
      case 'school':
        return Colors.blue;
      case 'medical':
        return Colors.red;
      case 'shopping':
        return Colors.orange;
      case 'sport':
        return Colors.green;
      case 'family':
        return Colors.purple;
      default:
        return Colors.teal;
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final eventDay = DateTime(date.year, date.month, date.day);
    final diff = eventDay.difference(today).inDays;

    if (diff == 0) return _l?.today ?? 'Today';
    if (diff == 1) return _l?.tomorrow ?? 'Tomorrow';
    if (diff < 7) {
      final days = [
        _l?.mon ?? 'Mon',
        _l?.tue ?? 'Tue',
        _l?.wed ?? 'Wed',
        _l?.thu ?? 'Thu',
        _l?.fri ?? 'Fri',
        _l?.sat ?? 'Sat',
        _l?.sun ?? 'Sun',
      ];
      return days[date.weekday - 1];
    }
    return '${date.day}/${date.month}';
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

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime _eventDateTime(ScheduleEvent event) {
    final parsedTime = _parseClockTime(event.time);
    return DateTime(
      event.date.year,
      event.date.month,
      event.date.day,
      parsedTime?.hour ?? 9,
      parsedTime?.minute ?? 0,
    );
  }

  DateTime? _choreDueDate(Chore chore) {
    final raw = chore.dueDate?.trim();
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  DateTime? _routeDeparture(PickupRoute route) {
    final parsedTime = _parseClockTime(route.departureTime);
    if (parsedTime == null) return null;
    final now = DateTime.now();
    return DateTime(
      now.year,
      now.month,
      now.day,
      parsedTime.hour,
      parsedTime.minute,
    );
  }

  TimeOfDay? _parseClockTime(String? value) {
    final raw = value?.trim();
    if (raw == null || raw.isEmpty) return null;
    final match = RegExp(r'(\d{1,2})[:.](\d{2})').firstMatch(raw);
    if (match == null) return null;
    final hour = int.tryParse(match.group(1)!);
    final minute = int.tryParse(match.group(2)!);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  String _timeLabel(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

  String _dayTimeLabel(DateTime date) {
    final now = DateTime.now();
    if (_dateOnly(date).isBefore(_dateOnly(now))) return 'Просрочено';
    if (_isSameDay(date, now)) return _timeLabel(date);
    return '${date.day}/${date.month}';
  }

  String? _responsibleLabel(ScheduleEvent event) {
    final participants = event.participantList;
    if (participants.isNotEmpty) return participants.first;
    return event.childName?.trim().isNotEmpty == true
        ? event.childName!.trim()
        : null;
  }

  String? _childNameById(int? id) {
    if (id == null) return null;
    for (final child in _children) {
      if (child.id == id) return child.name;
    }
    return null;
  }

  bool _isChoreDueToday(Chore chore) {
    final due = _choreDueDate(chore);
    if (due == null) return chore.frequency == 'daily';
    final today = _dateOnly(DateTime.now());
    final dueDay = _dateOnly(due);
    return dueDay.isAtSameMomentAs(today);
  }

  bool _isRouteRelevantToday(PickupRoute route) {
    final weekdays = route.weekdays?.trim().toLowerCase();
    if (weekdays == null || weekdays.isEmpty) return true;
    final weekdayNames = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
    final today = weekdayNames[DateTime.now().weekday - 1];
    return weekdays.contains(today) ||
        weekdays.contains(DateTime.now().weekday.toString());
  }

  // ── Navigation ─────────────────────────────────────────────────────────────

  void _push(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.familyDashboard),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: const [GlobalAppBarActions(color: Colors.white)],
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _ErrorBody(message: _error!, onRetry: _loadAll)
              : RefreshIndicator(
                onRefresh: _loadAll,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // ── Greeting ───────────────────────────────────────────
                    Text(
                      _greeting(l),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _todayLabel(l),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildDayScenarioCard(),
                    const SizedBox(height: 24),

                    // ── Quick Navigation ──────────────────────────────────
                    _sectionHeader(l.quickAccess),
                    const SizedBox(height: 8),
                    _quickNavRow(l),
                    const SizedBox(height: 24),

                    // ── Upcoming Schedule ─────────────────────────────────
                    _sectionHeader(
                      l.upcomingEvents,
                      trailing: TextButton(
                        onPressed: () => _push(const FamilyCalendarScreen()),
                        child: Text(l.seeAll),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_upcomingEvents.isEmpty)
                      _emptyPlaceholder(
                        Icons.event_available,
                        l.noUpcomingEvents,
                      )
                    else
                      ..._upcomingEvents.map((e) => _buildEventTile(e, l)),
                    const SizedBox(height: 24),

                    // ── Monthly Budget Summary ────────────────────────────
                    // ── Child Health Reminders ────────────────────────────
                    const SizedBox(height: 32),
                  ],
                ),
              ),
    );
  }

  Widget _buildDayScenarioCard() {
    final timeline = _dayTimelineItems;
    final risks = _dayRisks;
    final hasRisks = risks.isNotEmpty;
    final statusText = hasRisks ? 'Сегодня нужно внимание' : 'День собран';
    final statusColor = hasRisks ? Colors.orange : Colors.teal;
    final subtitle =
        '$_todayEventsCount событий · $_todayChoresCount задач · $_todayRoutesCount маршрутов · ${risks.length} рисков';

    final scheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 1,
      color: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: statusColor.withValues(alpha: 0.16),
                  child: Icon(
                    hasRisks
                        ? Icons.crisis_alert_outlined
                        : Icons.verified_outlined,
                    color: statusColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        statusText,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(color: Colors.grey[700], height: 1.3),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Открыть календарь',
                  onPressed: () => _push(const FamilyCalendarScreen()),
                  icon: const Icon(Icons.calendar_month_outlined),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _dayStatChip(
                  Icons.event_available,
                  'События',
                  _todayEventsCount,
                ),
                _dayStatChip(Icons.task_alt, 'Задачи', _todayChoresCount),
                _dayStatChip(
                  Icons.route_outlined,
                  'Маршруты',
                  _todayRoutesCount,
                ),
                _dayStatChip(
                  hasRisks ? Icons.warning_amber_rounded : Icons.check_circle,
                  'Риски',
                  risks.length,
                  color: hasRisks ? Colors.orange : Colors.teal,
                ),
              ],
            ),
            if (risks.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: risks.map(_riskChip).toList(),
              ),
            ],
            const SizedBox(height: 16),
            if (timeline.isEmpty)
              _dayEmptyState()
            else
              ...timeline.map(_timelineTile),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _scenarioQuickAction(
                  icon: Icons.route_outlined,
                  label: 'Маршрут',
                  onTap: () => _push(const LogisticsPage()),
                ),
                _scenarioQuickAction(
                  icon: Icons.calendar_month_outlined,
                  label: 'Календарь',
                  onTap: () => _push(const FamilyCalendarScreen()),
                ),
                _scenarioQuickAction(
                  icon: Icons.health_and_safety_outlined,
                  label: 'Медкарта',
                  onTap: () => _push(const HealthDashboardScreen()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayStatChip(
    IconData icon,
    String label,
    int value, {
    Color color = Colors.teal,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            '$label: $value',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _riskChip(_DayRiskItem risk) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: risk.color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(risk.icon, size: 15, color: risk.color),
          const SizedBox(width: 6),
          Text(
            risk.text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: risk.color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _timelineTile(_DayTimelineItem item) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: item.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 66,
              child: Text(
                item.timeLabel,
                style: TextStyle(
                  color: item.isRisk ? Colors.red : Colors.grey[700],
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
            Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: item.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(item.icon, color: item.color, size: 18),
                ),
                Container(
                  width: 2,
                  height: 30,
                  color: item.color.withValues(alpha: 0.16),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        if (item.isRisk)
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 16,
                            color: Colors.orange[700],
                          ),
                      ],
                    ),
                    if (item.detail.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.grey[700],
                          fontSize: 12,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              item.actionLabel,
              style: TextStyle(
                color: item.color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.teal.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome_outlined, color: Colors.teal[700]),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'На сегодня нет срочных дел. Можно добавить событие, маршрут или задачу.',
              style: TextStyle(color: Colors.grey[700], height: 1.3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scenarioQuickAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget buildProtectionCard({
    required FamilyRole? role,
    required bool canViewBudget,
  }) {
    final roleName = _roleTitle(role);
    final budgetText =
        canViewBudget
            ? 'Финансы доступны этой взрослой роли'
            : 'Семейный бюджет скрыт для этой роли';

    return Card(
      elevation: 2,
      color: Colors.teal[50],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: Colors.teal.withValues(alpha: 0.14),
              child: const Icon(Icons.verified_user, color: Colors.teal),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Приватный семейный центр',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Роль: $roleName. Данные сначала сохраняются локально на устройстве.',
                    style: TextStyle(color: Colors.grey[700], height: 1.3),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _privacyPill(
                        Icons.phone_android,
                        'Offline SQLite',
                        Colors.teal,
                      ),
                      _privacyPill(Icons.lock, budgetText, Colors.indigo),
                      _privacyPill(
                        Icons.sync,
                        'Ожидает sync: $_pendingLocalChanges',
                        _pendingLocalChanges > 0 ? Colors.orange : Colors.green,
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

  Widget _privacyPill(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildFamilyOpsOverview({
    required bool canViewBudget,
    required AppLocalizations l,
  }) {
    final canViewAllowance = ServiceScope.of(
      context,
    ).roles.can(Permission.viewAllowance);
    final nextEvent =
        _upcomingEvents.isEmpty
            ? 'Нет ближайших дел'
            : '${_formatDate(_upcomingEvents.first.date)}: ${_upcomingEvents.first.title}';

    final cards = [
      _opsCard(
        icon: Icons.route,
        title: 'Логистика',
        value: '${_upcomingEvents.length}',
        caption: nextEvent,
        color: Colors.blue,
        onTap: () => _push(const LogisticsPage()),
      ),
      _opsCard(
        icon: canViewBudget ? Icons.account_balance_wallet : Icons.savings,
        title: canViewBudget ? 'Финансы' : 'Карманные',
        value: canViewBudget ? _formatAmount(_monthTotal) : 'Личное',
        caption:
            canViewBudget
                ? 'forecast ${_formatAmount(_financeProjectedBalance)}'
                : 'Общий бюджет закрыт',
        color: Colors.green,
        onTap:
            canViewBudget
                ? () => _push(const MoneyHubScreen())
                : canViewAllowance
                ? () => _push(const AllowanceScreen())
                : null,
      ),
      _opsCard(
        icon: Icons.health_and_safety,
        title: 'Здоровье',
        value: '${_children.length}',
        caption: 'Записей: $_totalHealthRecords',
        color: Colors.red,
        onTap: () => _push(const HealthDashboardScreen()),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return Column(
            children:
                cards
                    .map(
                      (card) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: card,
                      ),
                    )
                    .toList(),
          );
        }

        return Row(
          children:
              cards
                  .map(
                    (card) => Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: card,
                      ),
                    ),
                  )
                  .toList(),
        );
      },
    );
  }

  Widget _opsCard({
    required IconData icon,
    required String title,
    required String value,
    required String caption,
    required Color color,
    VoidCallback? onTap,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.grey[600], fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right, color: Colors.grey[400]),
            ],
          ),
        ),
      ),
    );
  }

  String _roleTitle(FamilyRole? role) {
    switch (role) {
      case FamilyRole.familyAdmin:
        return 'Администратор';
      case FamilyRole.parent:
        return 'Родитель';
      case FamilyRole.caregiver:
        return 'Помощник';
      case FamilyRole.child:
        return 'Ребенок';
      case FamilyRole.doctor:
        return 'Doctor';
      case null:
        return 'Гость';
    }
  }

  // ── Section header with optional trailing widget ───────────────────────────

  Widget _sectionHeader(String title, {Widget? trailing}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  // ── Greeting ───────────────────────────────────────────────────────────────

  String _greeting(AppLocalizations l) {
    final hour = DateTime.now().hour;
    if (hour < 12) return l.goodMorning;
    if (hour < 17) return l.goodAfternoon;
    return l.goodEvening;
  }

  String _todayLabel(AppLocalizations l) {
    final now = DateTime.now();
    final months = [
      l.january,
      l.february,
      l.march,
      l.april,
      l.may,
      l.june,
      l.july,
      l.august,
      l.september,
      l.october,
      l.november,
      l.december,
    ];
    final days = [
      l.monday,
      l.tuesday,
      l.wednesday,
      l.thursday,
      l.friday,
      l.saturday,
      l.sunday,
    ];
    return '${days[now.weekday - 1]}, ${months[now.month - 1]} ${now.day}';
  }

  // ── Quick Navigation Row ───────────────────────────────────────────────────

  Widget _quickNavRow(AppLocalizations l) {
    final items = [
      _QuickNavItem(
        icon: Icons.calendar_month,
        label: l.calendar,
        color: Colors.blue,
        onTap: () => _push(const FamilyCalendarScreen()),
      ),
      _QuickNavItem(
        icon: Icons.shopping_cart_outlined,
        label: l.shopping,
        color: Colors.orange,
        onTap: () => _push(const ShoppingListScreen()),
      ),
      _QuickNavItem(
        icon: Icons.health_and_safety_outlined,
        label: l.health,
        color: Colors.red,
        onTap: () => _push(const HealthDashboardScreen()),
      ),
      if (ServiceScope.of(context).roles.can(Permission.viewDocuments))
        _QuickNavItem(
          icon: Icons.folder_shared,
          label: 'Документы',
          color: Colors.indigo,
          onTap: () => _push(const DocumentsScreen()),
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 520 ? 3 : 6;
        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.92,
          children: items.map(_buildQuickNavCard).toList(),
        );
      },
    );
  }

  Widget _buildQuickNavCard(_QuickNavItem item) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: item.onTap,
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: item.color.withValues(alpha: 0.15),
                child: Icon(item.icon, color: item.color),
              ),
              const SizedBox(height: 8),
              Text(
                item.label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Upcoming Event Tile ────────────────────────────────────────────────────

  AppLocalizations? _l;

  Widget _buildEventTile(ScheduleEvent event, AppLocalizations l) {
    _l = l;
    final color = _colorForCategory(event.category);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 2,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(_iconForCategory(event.category), color: color),
        ),
        title: Text(
          event.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          [
            _formatDate(event.date),
            if (event.time != null) event.time,
            if (event.childName != null) event.childName,
          ].join(' · '),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            _formatDate(event.date),
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  // ── Monthly Budget Card ────────────────────────────────────────────────────

  Widget buildBudgetCard(AppLocalizations l) {
    final balance = _familyBalance;
    final planned = _financePlannedTotal;
    final remaining = _financeProjectedBalance;
    final isOver = remaining < 0;
    final usagePercent = _budgetUsage.clamp(0.0, 1.0);

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      isOver
                          ? Colors.red.withValues(alpha: 0.15)
                          : Colors.teal.withValues(alpha: 0.15),
                  child: Icon(
                    isOver
                        ? Icons.warning_rounded
                        : Icons.account_balance_wallet,
                    color: isOver ? Colors.red : Colors.teal,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _formatAmount(balance),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: isOver ? Colors.red : null,
                        ),
                      ),
                      Text(
                        'forecast ${_formatAmount(remaining)}',
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color:
                        isOver
                            ? Colors.red.withValues(alpha: 0.1)
                            : Colors.green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isOver
                        ? l.overByAmount(_formatAmount(remaining.abs()))
                        : l.amountLeft(_formatAmount(remaining)),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isOver ? Colors.red : Colors.green[700],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: usagePercent,
                minHeight: 10,
                backgroundColor: Colors.grey[200],
                valueColor: AlwaysStoppedAnimation(
                  isOver
                      ? Colors.red
                      : usagePercent > 0.75
                      ? Colors.orange
                      : Colors.teal,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _budgetStat('planned', _formatAmount(planned)),
                _budgetStat(l.remaining, _formatAmount(remaining.abs())),
                _budgetStat(
                  l.usage,
                  '${(_budgetUsage * 100).toStringAsFixed(0)}%',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _budgetStat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
      ],
    );
  }

  String _formatAmount(double amount) {
    if (amount >= 1000000) {
      return '${(amount / 1000000).toStringAsFixed(1)}M';
    }
    if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(0)}K';
    }
    return amount.toStringAsFixed(0);
  }

  // ── Child Health Card ──────────────────────────────────────────────────────

  Widget buildChildHealthCard(Child child, AppLocalizations l) {
    final counts = _healthCounts[child.id] ?? {};
    final medCount = counts[HealthRecordType.medication] ?? 0;
    final vaccCount = counts[HealthRecordType.vaccination] ?? 0;
    final allergyCount = counts[HealthRecordType.allergy] ?? 0;
    final noteCount = counts[HealthRecordType.doctorNote] ?? 0;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _push(ChildProfileScreen(child: child)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundImage: AssetImage(child.photoUrl),
              ),
              const SizedBox(width: 14),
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
                    const SizedBox(height: 4),
                    Text(
                      l.ageGender(child.age, child.gender),
                      style: TextStyle(color: Colors.grey[600], fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _healthBadge(
                          Icons.medication,
                          l.medsShort(medCount),
                          Colors.teal,
                        ),
                        _healthBadge(
                          Icons.vaccines,
                          l.vaccShort(vaccCount),
                          Colors.blue,
                        ),
                        _healthBadge(
                          Icons.warning_amber_rounded,
                          l.allergyShort(allergyCount),
                          Colors.orange,
                        ),
                        if (noteCount > 0)
                          _healthBadge(
                            Icons.note_alt,
                            l.notesShort(noteCount),
                            Colors.purple,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  Widget _healthBadge(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ── Empty state ────────────────────────────────────────────────────────────

  Widget _emptyPlaceholder(IconData icon, String message) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        child: Column(
          children: [
            Icon(icon, size: 40, color: Colors.grey[400]),
            const SizedBox(height: 8),
            Text(message, style: TextStyle(color: Colors.grey[500])),
          ],
        ),
      ),
    );
  }
}

// ── Error body ───────────────────────────────────────────────────────────────

class _ErrorBody extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorBody({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context)!.somethingWentWrong,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 24),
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

// ── Quick-nav item data ──────────────────────────────────────────────────────

class _DayTimelineItem {
  final String timeLabel;
  final DateTime sortTime;
  final String title;
  final String detail;
  final IconData icon;
  final Color color;
  final String actionLabel;
  final VoidCallback onTap;
  final bool isRisk;

  const _DayTimelineItem({
    required this.timeLabel,
    required this.sortTime,
    required this.title,
    required this.detail,
    required this.icon,
    required this.color,
    required this.actionLabel,
    required this.onTap,
    this.isRisk = false,
  });
}

class _DayRiskItem {
  final IconData icon;
  final String text;
  final Color color;

  const _DayRiskItem({
    required this.icon,
    required this.text,
    required this.color,
  });
}

class _QuickNavItem {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickNavItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
}
