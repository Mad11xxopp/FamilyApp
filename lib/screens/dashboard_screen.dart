import 'package:flutter/material.dart';
import '../models/child.dart';
import '../models/expense.dart';
import '../models/schedule_event.dart';
import '../models/health_record.dart';
import '../services/budget_service.dart';
import '../services/health_service.dart';
import '../l10n/app_localizations.dart';
import '../widgets/service_scope.dart';
import 'family_calendar_screen.dart';
import 'tasks_screen.dart';
import 'shopping_list_screen.dart';
import 'budget_screen.dart';
import 'health_screen.dart';
import 'child_profile_screen.dart';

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
  List<Child> _children = [];
  Map<int, Map<HealthRecordType, int>> _healthCounts = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadAll();
  }

  Future<void> _loadAll() async {
    try {
      final locator = ServiceScope.of(context);

      final results = await Future.wait([
        locator.scheduleService.getUpcomingEvents(limit: 5),
        locator.budgetService.loadAll(),
        locator.healthService.loadDashboard(),
      ]);

      final events = results[0] as List<ScheduleEvent>;
      final budgetData = results[1] as BudgetData;
      final healthData = results[2] as HealthDashboardData;

      if (!mounted) return;
      setState(() {
        _upcomingEvents = events;
        _monthExpenses = budgetData.currentMonthExpenses;
        _monthlyBudgetLimit = budgetData.monthlyBudgetLimit;
        _children = healthData.children;
        _healthCounts = healthData.recordCounts;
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

  double get _monthTotal =>
      _monthExpenses.fold(0.0, (sum, e) => sum + e.amount);

  double get _budgetUsage =>
      _monthlyBudgetLimit > 0 ? _monthTotal / _monthlyBudgetLimit : 0;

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
      final days = [_l?.mon ?? 'Mon', _l?.tue ?? 'Tue', _l?.wed ?? 'Wed', _l?.thu ?? 'Thu', _l?.fri ?? 'Fri', _l?.sat ?? 'Sat', _l?.sun ?? 'Sun'];
      return days[date.weekday - 1];
    }
    return '${date.day}/${date.month}';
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
      ),
      body: _loading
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

                      // ── Quick Navigation ──────────────────────────────────
                      _sectionHeader(l.quickAccess),
                      const SizedBox(height: 8),
                      _quickNavRow(l),
                      const SizedBox(height: 24),

                      // ── Upcoming Schedule ─────────────────────────────────
                      _sectionHeader(
                        l.upcomingEvents,
                        trailing: TextButton(
                          onPressed: () =>
                              _push(const FamilyCalendarScreen()),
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
                      _sectionHeader(
                        l.monthlyBudget,
                        trailing: TextButton(
                          onPressed: () => _push(const BudgetScreen()),
                          child: Text(l.details),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildBudgetCard(l),
                      const SizedBox(height: 24),

                      // ── Child Health Reminders ────────────────────────────
                      _sectionHeader(
                        l.healthOverview,
                        trailing: TextButton(
                          onPressed: () =>
                              _push(const HealthDashboardScreen()),
                          child: Text(l.seeAll),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_children.isEmpty)
                        _emptyPlaceholder(
                          Icons.child_care,
                          l.noChildrenRegistered,
                        )
                      else
                        ..._children.map((c) => _buildChildHealthCard(c, l)),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
    );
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
      l.january, l.february, l.march, l.april, l.may, l.june,
      l.july, l.august, l.september, l.october, l.november, l.december,
    ];
    final days = [
      l.monday, l.tuesday, l.wednesday, l.thursday,
      l.friday, l.saturday, l.sunday,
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
        icon: Icons.check_circle_outline,
        label: l.tasks,
        color: Colors.indigo,
        onTap: () => _push(const TasksScreen()),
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
    ];

    return Row(
      children: items
          .map((item) => Expanded(child: _buildQuickNavCard(item)))
          .toList(),
    );
  }

  Widget _buildQuickNavCard(_QuickNavItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: item.onTap,
        child: Card(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: item.color.withOpacity(0.15),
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
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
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
          backgroundColor: color.withOpacity(0.15),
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
            color: color.withOpacity(0.1),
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

  Widget _buildBudgetCard(AppLocalizations l) {
    final spent = _monthTotal;
    final limit = _monthlyBudgetLimit;
    final remaining = limit - spent;
    final isOver = spent > limit;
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
                  backgroundColor: isOver
                      ? Colors.red.withOpacity(0.15)
                      : Colors.teal.withOpacity(0.15),
                  child: Icon(
                    isOver ? Icons.warning_rounded : Icons.account_balance_wallet,
                    color: isOver ? Colors.red : Colors.teal,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _formatAmount(spent),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: isOver ? Colors.red : null,
                        ),
                      ),
                      Text(
                        l.ofBudget(_formatAmount(limit)),
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isOver
                        ? Colors.red.withOpacity(0.1)
                        : Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isOver
                        ? l.overByAmount(_formatAmount(spent - limit))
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
                _budgetStat(l.spent, _formatAmount(spent)),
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

  Widget _buildChildHealthCard(Child child, AppLocalizations l) {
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
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _healthBadge(Icons.medication, l.medsShort(medCount),
                            Colors.teal),
                        _healthBadge(Icons.vaccines, l.vaccShort(vaccCount),
                            Colors.blue),
                        _healthBadge(Icons.warning_amber_rounded,
                            l.allergyShort(allergyCount), Colors.orange),
                        if (noteCount > 0)
                          _healthBadge(Icons.note_alt, l.notesShort(noteCount),
                              Colors.purple),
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
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600),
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
            Text(
              message,
              style: TextStyle(color: Colors.grey[500]),
            ),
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
