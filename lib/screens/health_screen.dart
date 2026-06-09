import 'package:flutter/material.dart';
import '../models/child.dart';
import '../services/health_service.dart';
import '../l10n/app_localizations.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/health_summary_card.dart';
import '../widgets/service_scope.dart';
import 'child_health_detail_screen.dart';
import 'emergency_contacts_screen.dart';
import 'emergency_health_card_screen.dart';

/// Lists every child in the family with a compact health summary.
/// Tapping a child card opens [ChildHealthDetailScreen].
///
/// If the current user belongs to a family, only children from that family
/// are shown. New children who join the family automatically appear here.
class HealthDashboardScreen extends StatefulWidget {
  const HealthDashboardScreen({super.key});

  @override
  State<HealthDashboardScreen> createState() => _HealthDashboardScreenState();
}

class _HealthDashboardScreenState extends State<HealthDashboardScreen> {
  HealthService get _healthService => ServiceScope.of(context).healthService;

  HealthOverviewData? _data;
  bool _loading = true;
  String? _error;
  bool _initialLoadDone = false;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialLoadDone) {
      _initialLoadDone = true;
      _loadData();
    }
  }

  Future<void> _loadData() async {
    final isFirstLoad = _data == null;
    if (isFirstLoad) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      // Scope to the current user's family when available.
      final locator = ServiceScope.of(context);
      final familyId = locator.roles.currentMember?.familyId;

      final data = await _healthService.getChildrenWithHealthRecords(
        familyId: familyId,
      );
      if (mounted) {
        setState(() {
          _data = data;
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      if (isFirstLoad) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      } else {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.refreshFailed(e.toString()),
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  // ── Navigation ─────────────────────────────────────────────────────────────

  void _openChildHealth(Child child) {
    if (child.id == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChildHealthDetailScreen(childId: child.id!),
      ),
    ).then((_) => _loadData());
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.childHealth),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Emergency card',
            icon: const Icon(Icons.emergency),
            onPressed:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const EmergencyHealthCardScreen(),
                  ),
                ),
          ),
          IconButton(
            tooltip: 'Emergency contacts',
            icon: const Icon(Icons.contact_phone),
            onPressed:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const EmergencyContactsScreen(),
                  ),
                ),
          ),
          const GlobalAppBarActions(color: Colors.white),
        ],
      ),
      body: switch ((_loading, _error, _data)) {
        (true, _, _) => const Center(child: CircularProgressIndicator()),
        (_, String err, null) => _ErrorView(message: err, onRetry: _loadData),
        (_, _, null) => const SizedBox.shrink(),
        (_, _, final data!) =>
          data.children.isEmpty
              ? const _EmptyView()
              : _ChildList(
                data: data,
                onChildTap: _openChildHealth,
                onRefresh: _loadData,
              ),
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// Private helper widgets
// ═══════════════════════════════════════════════════════════════════════════════

class _ChildList extends StatelessWidget {
  final HealthOverviewData data;
  final ValueChanged<Child> onChildTap;
  final Future<void> Function() onRefresh;

  const _ChildList({
    required this.data,
    required this.onChildTap,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: data.children.length + 1,
        itemBuilder: (_, index) {
          if (index == 0) return _SummaryBanner(data: data);
          final child = data.children[index - 1];
          final summary =
              data.summaries[child.id] ?? const ChildHealthSummary();
          return HealthSummaryCard(
            child: child,
            summary: summary,
            onTap: () => onChildTap(child),
          );
        },
      ),
    );
  }
}

class _SummaryBanner extends StatelessWidget {
  final HealthOverviewData data;
  const _SummaryBanner({required this.data});

  @override
  Widget build(BuildContext context) {
    final childCount = data.children.length;
    final recordCount = data.totalRecords;
    return Card(
      color: Colors.teal[700],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            const Icon(Icons.health_and_safety, color: Colors.white, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Family Health Overview',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$childCount ${childCount == 1 ? 'child' : 'children'}  |  '
                    '$recordCount health ${recordCount == 1 ? 'record' : 'records'}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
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

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.child_care, size: 64, color: Colors.teal[200]),
          const SizedBox(height: 12),
          Text(
            'No children registered yet.',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          const Text(
            'Add a child from the Home screen to get started.',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.red),
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context)!.failedToLoadHealth,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(message, style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(AppLocalizations.of(context)!.retry),
          ),
        ],
      ),
    );
  }
}
