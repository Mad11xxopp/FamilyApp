import 'package:flutter/material.dart';

import '../models/child.dart';
import '../models/health_record.dart';
import '../services/health_service.dart';
import '../widgets/service_scope.dart';

class EmergencyHealthCardScreen extends StatefulWidget {
  final int? childId;

  const EmergencyHealthCardScreen({super.key, this.childId});

  @override
  State<EmergencyHealthCardScreen> createState() =>
      _EmergencyHealthCardScreenState();
}

class _EmergencyHealthCardScreenState extends State<EmergencyHealthCardScreen> {
  bool _loading = true;
  String? _error;
  List<_EmergencyCardData> _cards = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    try {
      final locator = ServiceScope.of(context);
      final health = locator.healthService;
      final data = <_EmergencyCardData>[];

      if (widget.childId != null) {
        final childHealth = await health.loadChildHealth(widget.childId!);
        data.add(
          _EmergencyCardData.fromRecords(
            childHealth.child,
            childHealth.records,
          ),
        );
      } else {
        final familyId = locator.roles.currentMember?.familyId;
        final overview = await health.getChildrenWithHealthRecords(
          familyId: familyId,
        );
        for (final child in overview.children) {
          if (child.id == null) continue;
          final summary =
              overview.summaries[child.id] ?? const ChildHealthSummary();
          data.add(_EmergencyCardData.fromSummary(child, summary));
        }
      }

      if (!mounted) return;
      setState(() {
        _cards = data;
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
        title: const Text('Emergency Health Card'),
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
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
                    const _OfflineBanner(),
                    const SizedBox(height: 12),
                    if (_cards.isEmpty)
                      const _EmptyState()
                    else
                      ..._cards.map((card) => _EmergencyCard(data: card)),
                  ],
                ),
              ),
    );
  }
}

class _EmergencyCardData {
  final Child child;
  final List<HealthRecord> allergies;
  final List<HealthRecord> medications;
  final List<HealthRecord> illnesses;
  final List<HealthRecord> vaccinations;
  final HealthRecord? latestDoctorNote;

  const _EmergencyCardData({
    required this.child,
    required this.allergies,
    required this.medications,
    required this.illnesses,
    required this.vaccinations,
    required this.latestDoctorNote,
  });

  factory _EmergencyCardData.fromSummary(
    Child child,
    ChildHealthSummary summary,
  ) => _EmergencyCardData(
    child: child,
    allergies: summary.allergies,
    medications: summary.medications,
    illnesses: summary.illnesses,
    vaccinations: summary.vaccinations,
    latestDoctorNote: summary.latestNote,
  );

  factory _EmergencyCardData.fromRecords(
    Child child,
    List<HealthRecord> records,
  ) {
    final summary = ChildHealthSummary.fromRecords(records);
    return _EmergencyCardData.fromSummary(child, summary);
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.red.shade700,
      child: const Padding(
        padding: EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.offline_bolt, color: Colors.white),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Оффлайн-карта: открывается из локальной SQLite базы без интернета.',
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

class _EmergencyCard extends StatelessWidget {
  final _EmergencyCardData data;

  const _EmergencyCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final child = data.child;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundImage: AssetImage(child.photoUrl),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        child.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text('${child.age} лет • ${child.gender}'),
                    ],
                  ),
                ),
                const Icon(Icons.local_hospital, color: Colors.red),
              ],
            ),
            const SizedBox(height: 14),
            _Section(
              icon: Icons.warning_amber_rounded,
              title: 'Аллергии',
              records: data.allergies,
              empty: 'Аллергии не указаны',
              color: Colors.orange,
            ),
            _Section(
              icon: Icons.medication,
              title: 'Лекарства',
              records: data.medications,
              empty: 'Постоянных лекарств нет',
              color: Colors.blue,
              formatter: _medicationLabel,
            ),
            _Section(
              icon: Icons.sick,
              title: 'Хроника / болезни',
              records: data.illnesses,
              empty: 'Болезни не указаны',
              color: Colors.red,
            ),
            _Section(
              icon: Icons.vaccines,
              title: 'Вакцинации',
              records: data.vaccinations,
              empty: 'Вакцинации не записаны',
              color: Colors.green,
            ),
            if (data.latestDoctorNote != null) ...[
              const Divider(height: 24),
              Text(
                'Последняя заметка врача',
                style: TextStyle(
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(data.latestDoctorNote!.title),
              if (data.latestDoctorNote!.description.isNotEmpty)
                Text(
                  data.latestDoctorNote!.description,
                  style: TextStyle(color: Colors.grey.shade700),
                ),
            ],
          ],
        ),
      ),
    );
  }

  static String _medicationLabel(HealthRecord record) {
    final info = MedicationInfo.parse(record.description);
    final summary = info.summary;
    return summary.isEmpty ? record.title : '${record.title} • $summary';
  }
}

class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<HealthRecord> records;
  final String empty;
  final Color color;
  final String Function(HealthRecord record)? formatter;

  const _Section({
    required this.icon,
    required this.title,
    required this.records,
    required this.empty,
    required this.color,
    this.formatter,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 6),
          if (records.isEmpty)
            Text(empty, style: TextStyle(color: Colors.grey.shade600))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children:
                  records
                      .map(
                        (record) => Chip(
                          label: Text(formatter?.call(record) ?? record.title),
                          backgroundColor: color.withValues(alpha: 0.1),
                        ),
                      )
                      .toList(),
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('Нет детей для emergency card.')),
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
            const Text('Не удалось открыть emergency card'),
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
