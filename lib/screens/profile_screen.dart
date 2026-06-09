import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../l10n/app_localizations.dart';
import '../models/family_preference_profile.dart';
import '../services/recommendation_service.dart';
import '../widgets/notification_center_sheet.dart';
import '../widgets/notification_preferences_sheet.dart';
import '../widgets/service_scope.dart';
import 'allowance_screen.dart';
import 'chores_screen.dart';
import 'doctor_access_management_screen.dart';
import 'documents_screen.dart';
import 'family_calendar_screen.dart';
import 'family_dashboard_screen.dart';
import 'health_screen.dart';
import 'logistics_page.dart';
import 'money_hub_screen.dart';
import 'parent_onboarding_screen.dart';
import 'role_management_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<_ProfileRecommendationData>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _loadRecommendationData();
  }

  Future<_ProfileRecommendationData> _loadRecommendationData() async {
    final locator = ServiceScope.of(context);
    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid ?? locator.roles.currentMember?.uid ?? 'local';
    final recommendationService = locator.recommendationService;

    final profile = await recommendationService.loadProfile(uid);
    var childrenCount = 0;
    var healthRecords = 0;
    var upcomingEvents = 0;
    var monthExpenses = 0;
    var budgetLimit = 0.0;
    var pending = 0;

    try {
      final health = await locator.healthService.loadDashboard();
      childrenCount = health.children.length;
      healthRecords = health.recordCounts.values.fold<int>(
        0,
        (sum, counts) =>
            sum + counts.values.fold<int>(0, (inner, value) => inner + value),
      );
    } catch (_) {}

    try {
      upcomingEvents =
          (await locator.scheduleService.getUpcomingEvents(limit: 20)).length;
    } catch (_) {}

    if (locator.roles.can(Permission.viewBudget)) {
      try {
        final budget = await locator.budgetService.loadAll();
        monthExpenses = budget.expenses.length;
        budgetLimit = budget.monthlyBudgetLimit;
        pending += budget.pendingSyncCount;
      } catch (_) {}
    }

    try {
      pending += await locator.syncQueueDao.pendingCount();
      pending += await locator.healthService.pendingSyncCount();
    } catch (_) {}

    final recommendationContext = FamilyRecommendationContext(
      childrenCount: childrenCount,
      upcomingEventsCount: upcomingEvents,
      totalHealthRecords: healthRecords,
      monthExpensesCount: monthExpenses,
      monthlyBudgetLimit: budgetLimit,
      pendingLocalChanges: pending,
    );

    return _ProfileRecommendationData(
      uid: uid,
      profile: profile,
      context: recommendationContext,
      recommendations:
          profile == null
              ? const []
              : recommendationService.buildRecommendations(
                profile: profile,
                context: recommendationContext,
              ),
      scores:
          profile == null
              ? const []
              : recommendationService.sortedModuleScores(
                profile,
                context: recommendationContext,
              ),
    );
  }

  Future<void> _retakePriorities(String uid) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ParentOnboardingScreen(uid: uid)),
    );
    if (!mounted) return;
    setState(() => _future = _loadRecommendationData());
  }

  void _openRecommendation(FamilyRecommendation recommendation) {
    final route = recommendation.routeKey;
    Widget? screen;
    switch (route) {
      case 'schedule':
        screen = const FamilyCalendarScreen();
      case 'logistics':
        screen = const LogisticsPage();
      case 'health':
        screen = const HealthDashboardScreen();
      case 'budget':
        screen = const MoneyHubScreen();
      case 'allowance':
        screen = const AllowanceScreen();
      case 'chores':
        screen = const ChoresScreen();
      case 'documents':
        screen = const DocumentsScreen();
      case 'doctorAccess':
        screen = const DoctorAccessManagementScreen();
      case 'roles':
        screen = const RoleManagementScreen();
      case 'family':
        screen = const FamilyDashboardScreen();
    }

    if (route == 'notifications') {
      showNotificationPreferencesSheet(context);
      return;
    }
    if (route == 'communication') {
      showNotificationCenter(context);
      return;
    }
    if (screen == null) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen!));
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final locator = ServiceScope.of(context);
    final member = locator.roles.currentMember;
    final name =
        member?.name ??
        user?.email?.split('@').first ??
        AppLocalizations.of(context)!.user;
    final role = member?.role.name ?? 'unknown';
    final l = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: Colors.teal[50],
      appBar: AppBar(
        title: Text(l.profile),
        backgroundColor: Colors.teal,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _future = _loadRecommendationData());
          await _future;
        },
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _ProfileHeader(name: name, role: l.roleValue(role)),
            const SizedBox(height: 20),
            _EmailCard(email: user?.email ?? l.na),
            const SizedBox(height: 14),
            FutureBuilder<_ProfileRecommendationData>(
              future: _future,
              builder: (context, snapshot) {
                final data = snapshot.data;
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                return _RecommendationsPanel(
                  data: data,
                  onRetake:
                      data == null ? null : () => _retakePriorities(data.uid),
                  onOpen: _openRecommendation,
                );
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final String name;
  final String role;

  const _ProfileHeader({required this.name, required this.role});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Colors.teal,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 50,
            backgroundColor: Colors.white,
            child: Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: const TextStyle(fontSize: 40, color: Colors.teal),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            name,
            style: const TextStyle(
              fontSize: 22,
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            role,
            style: const TextStyle(fontSize: 16, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _EmailCard extends StatelessWidget {
  final String email;

  const _EmailCard({required this.email});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            const Icon(Icons.email, color: Colors.teal, size: 40),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Email',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    email,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecommendationsPanel extends StatelessWidget {
  final _ProfileRecommendationData? data;
  final VoidCallback? onRetake;
  final ValueChanged<FamilyRecommendation> onOpen;

  const _RecommendationsPanel({
    required this.data,
    required this.onRetake,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = this.data;

    if (data?.profile == null) {
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Family recommendations',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text(
                'Answer a short setup to calculate which modules should help your family first.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: onRetake,
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Set family priorities'),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Family recommendations',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                ),
                TextButton(onPressed: onRetake, child: const Text('Retake')),
              ],
            ),
            Text(
              'Calculated from your onboarding choices and current family data.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            if (data!.scores.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    data.scores.map((entry) {
                      final label =
                          RecommendationService.moduleLabels[entry.key] ??
                          entry.key;
                      return Chip(
                        label: Text('$label ${entry.value}%'),
                        avatar: const Icon(Icons.insights, size: 18),
                      );
                    }).toList(),
              ),
              const SizedBox(height: 14),
            ],
            if (data.recommendations.isEmpty)
              Text(
                'No high-priority actions yet. Add family data and pull to refresh.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              )
            else
              for (final recommendation in data.recommendations)
                _RecommendationTile(
                  recommendation: recommendation,
                  onOpen: () => onOpen(recommendation),
                ),
          ],
        ),
      ),
    );
  }
}

class _RecommendationTile extends StatelessWidget {
  final FamilyRecommendation recommendation;
  final VoidCallback onOpen;

  const _RecommendationTile({
    required this.recommendation,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final color = _moduleColor(recommendation.module);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.18),
          child: Text(
            '${recommendation.score}',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ),
        title: Text(
          recommendation.title,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(recommendation.reason),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onOpen,
      ),
    );
  }

  Color _moduleColor(String module) {
    switch (module) {
      case RecommendationService.moduleHealth:
      case RecommendationService.moduleDoctorAccess:
        return Colors.red;
      case RecommendationService.moduleBudget:
      case RecommendationService.moduleAllowance:
        return Colors.green;
      case RecommendationService.moduleLogistics:
        return Colors.deepPurple;
      case RecommendationService.moduleChores:
        return Colors.indigo;
      case RecommendationService.moduleDocuments:
        return Colors.blueGrey;
      case RecommendationService.moduleNotifications:
        return Colors.orange;
      default:
        return Colors.teal;
    }
  }
}

class _ProfileRecommendationData {
  final String uid;
  final FamilyPreferenceProfile? profile;
  final FamilyRecommendationContext context;
  final List<FamilyRecommendation> recommendations;
  final List<MapEntry<String, int>> scores;

  const _ProfileRecommendationData({
    required this.uid,
    required this.profile,
    required this.context,
    required this.recommendations,
    required this.scores,
  });
}
