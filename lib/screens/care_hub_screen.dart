import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/chore.dart';
import '../services/health_service.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/service_scope.dart';
import 'chores_screen.dart';
import 'doctor_access_management_screen.dart';
import 'emergency_contacts_screen.dart';
import 'emergency_health_card_screen.dart';
import 'health_screen.dart';

class CareHubScreen extends StatefulWidget {
  const CareHubScreen({super.key});

  @override
  State<CareHubScreen> createState() => _CareHubScreenState();
}

class _CareHubScreenState extends State<CareHubScreen> {
  HealthDashboardData? _health;
  List<Chore> _chores = const [];
  int _emergencyContacts = 0;
  bool _loaded = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _error = null;
    });

    try {
      final locator = ServiceScope.of(context);
      final roles = locator.roles;
      final health =
          roles.can(Permission.viewHealth)
              ? await locator.healthService.loadDashboard()
              : null;
      final chores =
          roles.can(Permission.viewChores)
              ? await locator.choreService.getAllChores()
              : <Chore>[];
      final contacts =
          roles.can(Permission.viewEmergencyContacts)
              ? await locator.emergencyContactService.getContacts()
              : const [];

      if (!mounted) return;
      setState(() {
        _health = health;
        _chores = chores;
        _emergencyContacts = contacts.length;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Не удалось обновить данные заботы.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final roles = ServiceScope.of(context).roles;
    final canHealth = roles.can(Permission.viewHealth);
    final canChores = roles.can(Permission.viewChores);
    final canEmergency = roles.can(Permission.viewEmergencyContacts);
    final canManageDoctorAccess = roles.can(Permission.manageDoctorAccess);
    final actions = [
      if (canHealth)
        _HubAction(
          icon: Icons.health_and_safety_outlined,
          title: 'Здоровье',
          subtitle: 'Медкарты, лекарства, справки',
          value: '${_health?.totalRecords ?? 0} записей',
          color: Colors.red,
          screen: const HealthDashboardScreen(),
        ),
      if (canChores)
        _HubAction(
          icon: Icons.checklist_outlined,
          title: 'Задачи',
          subtitle: 'Дом, повторы и награды',
          value: '$_openChores активных',
          color: Colors.indigo,
          screen: const ChoresScreen(),
        ),
      if (canEmergency)
        const _HubAction(
          icon: Icons.emergency_outlined,
          title: 'SOS-карта',
          subtitle: 'Оффлайн данные для экстренной ситуации',
          value: 'Открыть',
          color: Colors.deepOrange,
          screen: EmergencyHealthCardScreen(),
        ),
      if (canEmergency)
        _HubAction(
          icon: Icons.contact_phone_outlined,
          title: 'Контакты',
          subtitle: 'Кто может помочь или забрать ребенка',
          value: '$_emergencyContacts контактов',
          color: Colors.blueGrey,
          screen: const EmergencyContactsScreen(),
        ),
      if (canManageDoctorAccess)
        const _HubAction(
          icon: Icons.medical_information_outlined,
          title: 'Doctor access',
          subtitle: 'Approve or reject child medical profile access',
          value: 'Review',
          color: Colors.teal,
          screen: DoctorAccessManagementScreen(),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Забота'),
        actions: const [GlobalAppBarActions()],
      ),
      body:
          actions.isEmpty
              ? const _EmptyCareState()
              : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      _InlineNotice(message: _error!),
                    ],
                    const _SectionHeader(title: 'Центр заботы'),
                    const SizedBox(height: 10),
                    _ActionGrid(actions: actions),
                  ],
                ),
              ),
    );
  }

  int get _openChores => _chores.where((item) => !item.isCompleted).length;
}

class CareOverviewCard extends StatelessWidget {
  final int childCount;
  final int openChores;
  final bool loading;

  const CareOverviewCard({
    super.key,
    required this.childCount,
    required this.openChores,
    required this.loading,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer.withValues(alpha: 0.54),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.tertiary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.shield_outlined, color: scheme.tertiary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Забота и безопасность',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Здоровье, обязанности и экстренные данные без лишнего шума',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onTertiaryContainer.withValues(
                          alpha: 0.72,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatusPill(icon: Icons.child_care, label: '$childCount детей'),
              _StatusPill(icon: Icons.task_alt, label: '$openChores задач'),
              const _StatusPill(icon: Icons.offline_pin, label: 'оффлайн'),
              const _StatusPill(icon: Icons.lock_outline, label: 'приватно'),
            ],
          ),
          if (loading) ...[
            const SizedBox(height: 14),
            LinearProgressIndicator(
              minHeight: 2,
              backgroundColor: scheme.surface.withValues(alpha: 0.35),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _StatusPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: scheme.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class CareMetricGrid extends StatelessWidget {
  final List<MetricData> metrics;

  const CareMetricGrid({super.key, required this.metrics});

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
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: columns == 4 ? 1.55 : 1.25,
          ),
          itemCount: metrics.length,
          itemBuilder: (context, index) => _MetricCard(data: metrics[index]),
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  final MetricData data;

  const _MetricCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(data.icon, size: 18, color: data.color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            data.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            data.helper,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _ActionGrid extends StatelessWidget {
  final List<_HubAction> actions;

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
  final _HubAction action;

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
              const SizedBox(height: 10),
              Text(
                action.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: action.color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SafetyStrip extends StatelessWidget {
  const SafetyStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = const [
      (Icons.offline_pin_outlined, 'Оффлайн карта'),
      (Icons.lock_outline, 'Локальная защита'),
      (Icons.notifications_active_outlined, 'Напоминания'),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children:
            items
                .map(
                  (item) => Chip(
                    avatar: Icon(item.$1, size: 16),
                    label: Text(item.$2),
                    visualDensity: VisualDensity.compact,
                  ),
                )
                .toList(),
      ),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  final String message;

  const _InlineNotice({required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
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

class _EmptyCareState extends StatelessWidget {
  const _EmptyCareState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text('Нет доступных разделов заботы.'),
      ),
    );
  }
}

class MetricData {
  final String label;
  final String value;
  final String helper;
  final IconData icon;
  final Color color;

  const MetricData({
    required this.label,
    required this.value,
    required this.helper,
    required this.icon,
    required this.color,
  });
}

class _HubAction {
  final IconData icon;
  final String title;
  final String subtitle;
  final String value;
  final Color color;
  final Widget screen;

  const _HubAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.color,
    required this.screen,
  });
}
