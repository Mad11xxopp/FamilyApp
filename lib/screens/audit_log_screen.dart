import 'package:flutter/material.dart';

import '../models/audit_log_entry.dart';
import '../widgets/service_scope.dart';

class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  bool _loading = true;
  String? _error;
  List<AuditLogEntry> _entries = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    try {
      final entries = await ServiceScope.of(context).auditLogService.recent();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Журнал действий'),
        backgroundColor: Colors.teal,
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _ErrorState(message: _error!, onRetry: _load)
              : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const _AuditBanner(),
                    const SizedBox(height: 12),
                    if (_entries.isEmpty)
                      const _EmptyState()
                    else
                      ..._entries.map((entry) => _AuditTile(entry: entry)),
                  ],
                ),
              ),
    );
  }
}

class _AuditBanner extends StatelessWidget {
  const _AuditBanner();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.teal.shade700,
      child: const Padding(
        padding: EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.history, color: Colors.white),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Локальный журнал родительских изменений: здоровье, деньги, маршруты.',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuditTile extends StatelessWidget {
  final AuditLogEntry entry;

  const _AuditTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _color.withValues(alpha: 0.12),
          child: Icon(_icon, color: _color),
        ),
        title: Text(entry.summary),
        subtitle: Text(
          [
            entry.actorName ?? entry.actorUid ?? 'Локально',
            _formatDate(entry.createdAt),
          ].join(' • '),
        ),
        trailing: Text(
          entry.action,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
        ),
      ),
    );
  }

  Color get _color {
    switch (entry.targetType) {
      case 'health_record':
        return Colors.red;
      case 'allowance':
        return Colors.green;
      case 'pickup_route':
        return Colors.blue;
      case 'emergency_contact':
        return Colors.orange;
      default:
        return Colors.teal;
    }
  }

  IconData get _icon {
    switch (entry.targetType) {
      case 'health_record':
        return Icons.health_and_safety;
      case 'allowance':
        return Icons.savings;
      case 'pickup_route':
        return Icons.route;
      case 'emergency_contact':
        return Icons.contact_phone;
      default:
        return Icons.event_note;
    }
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('Журнал пока пуст.')),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 44),
            const SizedBox(height: 12),
            const Text('Не удалось открыть журнал'),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Повторить'),
            ),
          ],
        ),
      ),
    );
  }
}
