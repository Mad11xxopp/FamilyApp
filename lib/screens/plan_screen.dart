import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../l10n/app_localizations.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/service_scope.dart';
import 'activities_page.dart';
import 'documents_screen.dart';
import 'family_calendar_screen.dart';
import 'logistics_page.dart';
import 'shopping_list_screen.dart';
import 'today_progress_screen.dart';

class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final roles = ServiceScope.of(context).roles;
    final l = AppLocalizations.of(context)!;

    final actions = [
      const _PlanAction(
        title: 'Today\'s Progress',
        subtitle: 'Fresh daily priorities from family plan',
        icon: Icons.task_alt_outlined,
        color: Colors.green,
        screen: TodayProgressScreen(),
      ),
      if (roles.can(Permission.viewSchedule))
        const _PlanAction(
          title: 'Shared Calendar',
          subtitle: 'Family plans visible to everyone',
          icon: Icons.calendar_month_outlined,
          color: Colors.teal,
          screen: FamilyCalendarScreen(),
        ),
      const _PlanAction(
        title: 'Events',
        subtitle: 'Family events with status, dates, and photos',
        icon: Icons.event_available_outlined,
        color: Colors.blue,
        screen: ActivitiesPage(),
      ),
      if (roles.can(Permission.viewPickupRoutes))
        const _PlanAction(
          title: 'Routes',
          subtitle: 'Pickup, ETA, and warnings',
          icon: Icons.alt_route_outlined,
          color: Colors.orange,
          screen: LogisticsPage(),
        ),
      if (roles.can(Permission.viewDocuments))
        const _PlanAction(
          title: 'Documents',
          subtitle: 'School, insurance, and family files',
          icon: Icons.folder_shared_outlined,
          color: Colors.deepOrange,
          screen: DocumentsScreen(),
        ),
      if (roles.can(Permission.viewShoppingList))
        _PlanAction(
          title: l.shoppingList,
          subtitle: l.groceriesAndEssentials,
          icon: Icons.shopping_cart_outlined,
          color: Colors.orange,
          screen: const ShoppingListScreen(),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(l.myPlans),
        actions: const [GlobalAppBarActions()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          const _SectionHeader(title: 'Planning'),
          const SizedBox(height: 10),
          _ActionGrid(actions: actions),
        ],
      ),
    );
  }
}

class _ActionGrid extends StatelessWidget {
  final List<_PlanAction> actions;

  const _ActionGrid({required this.actions});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 720 ? 4 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: columns == 4 ? 1.35 : 1.0,
          ),
          itemCount: actions.length,
          itemBuilder: (context, index) => _ActionTile(action: actions[index]),
        );
      },
    );
  }
}

class _ActionTile extends StatelessWidget {
  final _PlanAction action;

  const _ActionTile({required this.action});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.65)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => action.screen),
            ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: action.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(action.icon, color: action.color),
                  ),
                  const Spacer(),
                  Icon(Icons.arrow_forward, size: 18, color: scheme.primary),
                ],
              ),
              const Spacer(),
              Text(
                action.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                action.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
    );
  }
}

class _PlanAction {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Widget screen;

  const _PlanAction({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.screen,
  });
}
