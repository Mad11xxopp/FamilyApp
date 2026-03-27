import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../l10n/app_localizations.dart';
import '../widgets/service_scope.dart';
import '../models/child.dart';
import 'dashboard_screen.dart';
import 'plan_screen.dart';
import 'budget_screen.dart';
import 'health_screen.dart';
import 'settings_screen.dart';
import 'family_dashboard_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int index = 0;
  bool _loading = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _seedIfNeeded();
  }

  Future<void> _seedIfNeeded() async {
    final locator = ServiceScope.of(context);
    final children = await locator.childRepo.getAll();
    final familyId = locator.roles.currentMember?.familyId;

    // Seed default children if DB is empty (first launch migration).
    if (children.isEmpty) {
      await locator.childRepo.add(Child(
        name: 'Ali',
        age: 6,
        gender: 'Male',
        photoUrl: 'assets/Kid1.jpeg',
        medications: ['Vitamin D', 'Cough Syrup'],
        illnesses: ['Allergy'],
        familyId: familyId,
      ));
      await locator.childRepo.add(Child(
        name: 'Sara',
        age: 4,
        gender: 'Female',
        photoUrl: 'assets/Kid2.jpeg',
        medications: [],
        illnesses: [],
        familyId: familyId,
      ));
    }
    if (mounted) setState(() { _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final roles = ServiceScope.of(context).roles;
    final l = AppLocalizations.of(context)!;

    // Build tab list based on the current user's permissions.
    final tabs = <_Tab>[
      // Dashboard is visible to everyone.
      _Tab(
        screen: const DashboardScreen(),
        item: BottomNavigationBarItem(
          icon: const Icon(Icons.dashboard), label: l.dashboard,
        ),
      ),
      // Plan tab — requires viewSchedule.
      if (roles.can(Permission.viewSchedule))
        _Tab(
          screen: const PlanScreen(),
          item: BottomNavigationBarItem(
            icon: const Icon(Icons.calendar_month), label: l.plan,
          ),
        ),
      // Budget tab — requires viewBudget.
      if (roles.can(Permission.viewBudget))
        _Tab(
          screen: const BudgetScreen(),
          item: BottomNavigationBarItem(
            icon: const Icon(Icons.attach_money), label: l.budget,
          ),
        ),
      // Health tab — requires viewHealth.
      if (roles.can(Permission.viewHealth))
        _Tab(
          screen: const HealthDashboardScreen(),
          item: BottomNavigationBarItem(
            icon: const Icon(Icons.health_and_safety), label: l.health,
          ),
        ),
      // Family tab — requires manageFamily.
      if (roles.can(Permission.manageFamily))
        _Tab(
          screen: const FamilyDashboardScreen(),
          item: const BottomNavigationBarItem(
            icon: Icon(Icons.family_restroom), label: 'Family',
          ),
        ),
      // Settings is always visible.
      _Tab(
        screen: const SettingsScreen(),
        item: BottomNavigationBarItem(
          icon: const Icon(Icons.settings), label: l.settings,
        ),
      ),
    ];

    // Clamp index in case tabs shrunk after a role change.
    final safeIndex = index.clamp(0, tabs.length - 1);

    return Scaffold(
      body: tabs[safeIndex].screen,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: safeIndex,
        onTap: (i) => setState(() => index = i),
        type: BottomNavigationBarType.fixed,
        items: tabs.map((t) => t.item).toList(),
      ),
    );
  }
}

class _Tab {
  final Widget screen;
  final BottomNavigationBarItem item;
  const _Tab({required this.screen, required this.item});
}
