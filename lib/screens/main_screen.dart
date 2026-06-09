import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../l10n/app_localizations.dart';
import '../widgets/service_scope.dart';
import 'care_hub_screen.dart';
import 'dashboard_screen.dart';
import 'doctor_dashboard_screen.dart';
import 'money_hub_screen.dart';
import 'plan_screen.dart';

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
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final roles = ServiceScope.of(context).roles;
    if (roles.currentRole == FamilyRole.doctor) {
      return const DoctorDashboardScreen();
    }

    final l = AppLocalizations.of(context)!;
    final canSeeMoney =
        roles.can(Permission.viewBudget) || roles.can(Permission.viewAllowance);
    final canSeeCare =
        roles.can(Permission.viewHealth) ||
        roles.can(Permission.viewChores) ||
        roles.can(Permission.viewPickupRoutes) ||
        roles.can(Permission.viewEmergencyContacts);

    final tabs = <_Tab>[
      _Tab(
        screen: const DashboardScreen(),
        destination: NavigationDestination(
          icon: const Icon(Icons.dashboard_outlined),
          selectedIcon: const Icon(Icons.dashboard),
          label: l.dashboard,
        ),
      ),
      if (roles.can(Permission.viewSchedule))
        _Tab(
          screen: const PlanScreen(),
          destination: NavigationDestination(
            icon: const Icon(Icons.calendar_month_outlined),
            selectedIcon: const Icon(Icons.calendar_month),
            label: l.plan,
          ),
        ),
      if (canSeeMoney)
        const _Tab(
          screen: MoneyHubScreen(),
          destination: NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Деньги',
          ),
        ),
      if (canSeeCare)
        const _Tab(
          screen: CareHubScreen(),
          destination: NavigationDestination(
            icon: Icon(Icons.volunteer_activism_outlined),
            selectedIcon: Icon(Icons.volunteer_activism),
            label: 'Забота',
          ),
        ),
    ];

    final safeIndex = index.clamp(0, tabs.length - 1);

    return Scaffold(
      body: tabs[safeIndex].screen,
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: (i) => setState(() => index = i),
        height: 68,
        elevation: 3,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: tabs.map((t) => t.destination).toList(),
      ),
    );
  }
}

class _Tab {
  final Widget screen;
  final NavigationDestination destination;

  const _Tab({required this.screen, required this.destination});
}
