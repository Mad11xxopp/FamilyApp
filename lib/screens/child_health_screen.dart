import 'package:flutter/material.dart';
import '../models/health_record.dart';
import '../services/health_service.dart';
import '../l10n/app_localizations.dart';
import '../widgets/service_scope.dart';

/// Detailed health-record screen for a single child.
///
/// Shows five tabs — Allergies, Medications, Illnesses, Vaccinations, and
/// Doctor Notes — each listing the relevant [HealthRecord] entries.
/// Supports adding and deleting records with loading / empty / error states.
class ChildHealthScreen extends StatefulWidget {
  final int childId;

  const ChildHealthScreen({super.key, required this.childId});

  @override
  State<ChildHealthScreen> createState() => _ChildHealthScreenState();
}

class _ChildHealthScreenState extends State<ChildHealthScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  HealthService get _healthService => ServiceScope.of(context).healthService;

  ChildHealthData? _data;
  bool _loading = true;
  String? _error;

  static const _tabs = [
    HealthRecordType.allergy,
    HealthRecordType.medication,
    HealthRecordType.illness,
    HealthRecordType.vaccination,
    HealthRecordType.doctorNote,
  ];

  List<String> _tabLabels(AppLocalizations l) => [
    l.allergies,
    l.medications,
    l.illnesses,
    l.vaccinations,
    l.doctorNotes,
  ];

  static const _tabIcons = [
    Icons.warning_amber_rounded,
    Icons.medication,
    Icons.local_hospital,
    Icons.vaccines,
    Icons.note_alt,
  ];

  static const _tabColors = [
    Colors.orange,
    Colors.blue,
    Colors.red,
    Colors.green,
    Colors.purple,
  ];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadData();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (_data == null) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final data = await _healthService.loadChildHealth(widget.childId);
      if (mounted) {
        setState(() {
          _data = data;
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        if (_data != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)!.refreshFailed(e.toString()),
              ),
              backgroundColor: Colors.orange,
            ),
          );
          setState(() {
            _loading = false;
          });
        } else {
          setState(() {
            _error = e.toString();
            _loading = false;
          });
        }
      }
    }
  }

  // ── Add record dialog ──────────────────────────────────────────────────────

  Future<void> _showAddDialog(HealthRecordType type) async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final tabIndex = _tabs.indexOf(type);
    final l = AppLocalizations.of(context)!;
    final tabLabels = _tabLabels(l);

    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text('${l.add} ${tabLabels[tabIndex]}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    labelText: l.title,
                    border: const OutlineInputBorder(),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  decoration: InputDecoration(
                    labelText: l.detailsOptional,
                    border: const OutlineInputBorder(),
                  ),
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l.cancel),
              ),
              ElevatedButton(
                onPressed: () {
                  if (titleCtrl.text.trim().isEmpty) return;
                  Navigator.pop(ctx, true);
                },
                child: Text(l.save),
              ),
            ],
          ),
    );

    if (confirmed != true) return;

    final record = HealthRecord(
      childId: widget.childId,
      type: type,
      title: titleCtrl.text.trim(),
      description: descCtrl.text.trim(),
      date:
          (type == HealthRecordType.vaccination ||
                  type == HealthRecordType.doctorNote)
              ? DateTime.now()
              : null,
    );

    // Optimistic update.
    if (_data != null) {
      setState(() {
        _data = _data!.copyWith(records: [record, ..._data!.records]);
      });
    }

    await _healthService.addHealthRecord(record);
    _loadData();
  }

  // ── Delete record ──────────────────────────────────────────────────────────

  Future<void> _deleteRecord(HealthRecord record) async {
    if (record.id == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) {
        final l = AppLocalizations.of(context)!;
        return AlertDialog(
          title: Text(l.deleteRecord),
          content: Text(l.deleteRecordConfirm(record.title)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.delete, style: const TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
    if (confirm != true) return;

    if (_data != null) {
      setState(() {
        _data = _data!.copyWith(
          records: _data!.records.where((r) => r.id != record.id).toList(),
        );
      });
    }

    await _healthService.deleteHealthRecord(record.id!);
    _loadData();
  }

  // ── UI helpers ─────────────────────────────────────────────────────────────

  Widget _buildRecordList(HealthRecordType type) {
    final l = AppLocalizations.of(context)!;
    final tabLabels = _tabLabels(l);
    final records = _data!.byType(type);
    final tabIndex = _tabs.indexOf(type);
    final color = _tabColors[tabIndex];

    if (records.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_tabIcons[tabIndex], size: 48, color: color.withAlpha(100)),
            const SizedBox(height: 12),
            Text(
              l.noRecordedYet(tabLabels[tabIndex].toLowerCase()),
              style: TextStyle(color: Colors.grey[600], fontSize: 15),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _showAddDialog(type),
              icon: const Icon(Icons.add),
              label: Text('${l.add} ${tabLabels[tabIndex]}'),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: records.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (_, i) {
        final r = records[i];
        return Dismissible(
          key: ValueKey(r.id ?? r.hashCode),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            decoration: BoxDecoration(
              color: Colors.red[400],
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.delete, color: Colors.white),
          ),
          confirmDismiss: (_) async {
            await _deleteRecord(r);
            return false;
          },
          child: Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            elevation: 2,
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: color.withAlpha(40),
                child: Icon(_tabIcons[tabIndex], color: color, size: 22),
              ),
              title: Text(
                r.title,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (r.description.isNotEmpty)
                    Text(
                      r.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (r.date != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${r.date!.year}-${r.date!.month.toString().padLeft(2, '0')}-${r.date!.day.toString().padLeft(2, '0')}',
                        style: TextStyle(color: Colors.grey[500], fontSize: 12),
                      ),
                    ),
                ],
              ),
              trailing: IconButton(
                icon: Icon(Icons.delete_outline, color: Colors.grey[400]),
                onPressed: () => _deleteRecord(r),
              ),
            ),
          ),
        );
      },
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final child = _data?.child;
    final l = AppLocalizations.of(context)!;
    final tabLabels = _tabLabels(l);

    return Scaffold(
      appBar: AppBar(
        title: Text(child?.name ?? l.healthRecords),
        backgroundColor: Colors.teal,
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          indicatorColor: Colors.white,
          tabs: List.generate(
            _tabs.length,
            (i) => Tab(icon: Icon(_tabIcons[i], size: 20), text: tabLabels[i]),
          ),
        ),
      ),
      floatingActionButton:
          (_data != null)
              ? FloatingActionButton(
                backgroundColor: Colors.teal,
                onPressed: () => _showAddDialog(_tabs[_tabCtrl.index]),
                child: const Icon(Icons.add),
              )
              : null,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final l = AppLocalizations.of(context)!;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            Text(
              l.failedToLoadHealth,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadData,
              icon: const Icon(Icons.refresh),
              label: Text(l.retry),
            ),
          ],
        ),
      );
    }

    final data = _data!;

    return Column(
      children: [
        // Child info header
        Container(
          color: Colors.teal[50],
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundImage: AssetImage(data.child.photoUrl),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.child.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      l.ageGender(data.child.age, data.child.gender),
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l.healthRecordsCount(data.records.length),
                      style: TextStyle(
                        color: Colors.teal[700],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Tab content
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadData,
            child: TabBarView(
              controller: _tabCtrl,
              children: _tabs.map(_buildRecordList).toList(),
            ),
          ),
        ),
      ],
    );
  }
}
