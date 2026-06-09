import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../models/child.dart';
import '../models/health_record.dart';
import '../services/health_service.dart'
    show HealthService, ChildHealthData, MedicationInfo;
import '../services/role_service.dart';
import '../l10n/app_localizations.dart';
import '../widgets/service_scope.dart';
import 'add_edit_health_record_screen.dart';
import 'emergency_health_card_screen.dart';

/// Detail screen for a single child's health profile.
///
/// Shows the child's profile at the top followed by collapsible sections for
/// each health-record category.  Supports **adding**, **editing**, and
/// **deleting** records — the edit capability distinguishes this screen from
/// the tab-based [ChildHealthScreen].
class ChildHealthDetailScreen extends StatefulWidget {
  final int childId;

  const ChildHealthDetailScreen({super.key, required this.childId});

  @override
  State<ChildHealthDetailScreen> createState() =>
      _ChildHealthDetailScreenState();
}

class _ChildHealthDetailScreenState extends State<ChildHealthDetailScreen> {
  HealthService get _healthService => ServiceScope.of(context).healthService;
  RoleService get _roleService => ServiceScope.of(context).roles;

  /// Full CRUD — parent & familyAdmin.
  bool get _canEdit => _roleService.can(Permission.editHealth);

  /// Update existing records — caregiver (+ parent/admin).
  bool get _canUpdate => _roleService.can(Permission.updateHealth);

  ChildHealthData? _data;
  bool _loading = true;
  String? _error;

  // Track which sections are expanded — all open by default.
  final Map<HealthRecordType, bool> _expanded = {
    for (final t in HealthRecordType.values) t: true,
  };

  // ── Section metadata ─────────────────────────────────────────────────────

  Map<HealthRecordType, String> _sectionLabels(AppLocalizations l) => {
    HealthRecordType.allergy: l.allergies,
    HealthRecordType.medication: l.medications,
    HealthRecordType.illness: l.illnesses,
    HealthRecordType.vaccination: l.vaccinations,
    HealthRecordType.doctorNote: l.doctorNotes,
  };

  static const _sectionIcons = {
    HealthRecordType.allergy: Icons.warning_amber_rounded,
    HealthRecordType.medication: Icons.medication,
    HealthRecordType.illness: Icons.local_hospital,
    HealthRecordType.vaccination: Icons.vaccines,
    HealthRecordType.doctorNote: Icons.note_alt,
  };

  static const _sectionColors = {
    HealthRecordType.allergy: Colors.orange,
    HealthRecordType.medication: Colors.blue,
    HealthRecordType.illness: Colors.red,
    HealthRecordType.vaccination: Colors.green,
    HealthRecordType.doctorNote: Colors.purple,
  };

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_data == null) _loadData();
  }

  Future<void> _loadData() async {
    if (_data == null) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      await _healthService.syncSharedMedicalProfileForChild(widget.childId);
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
          setState(() => _loading = false);
        } else {
          setState(() {
            _error = e.toString();
            _loading = false;
          });
        }
      }
    }
  }

  // ── Add / Edit via AddEditHealthRecordScreen ────────────────────────────────

  /// Navigates to [AddEditHealthRecordScreen] for creating or editing a record.
  /// On save the returned [HealthRecord] is persisted through [HealthService]
  /// and the local list is refreshed.
  Future<void> _openRecordForm(
    HealthRecordType type, {
    HealthRecord? existing,
  }) async {
    final result = await Navigator.push<HealthRecord>(
      context,
      MaterialPageRoute(
        builder:
            (_) =>
                existing != null
                    ? AddEditHealthRecordScreen(existing: existing)
                    : AddEditHealthRecordScreen(
                      childId: widget.childId,
                      initialType: type,
                    ),
      ),
    );

    if (result == null) return; // user cancelled

    if (existing != null) {
      // Edit — optimistic update then persist.
      _replaceRecord(existing, result);
      await _healthService.updateHealthRecord(result);
    } else {
      // Add — optimistic insert then persist.
      if (_data != null) {
        setState(() {
          _data = _data!.copyWith(records: [result, ..._data!.records]);
        });
      }
      await _healthService.addHealthRecord(result);
    }

    _loadData(); // full refresh from DB
  }

  // ── Delete ─────────────────────────────────────────────────────────────────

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

  // ── Helpers ────────────────────────────────────────────────────────────────

  void _replaceRecord(HealthRecord old, HealthRecord updated) {
    if (_data == null) return;
    setState(() {
      _data = _data!.copyWith(
        records:
            _data!.records.map((r) => r.id == old.id ? updated : r).toList(),
      );
    });
  }

  String _formatDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _shortMonth(int m) => _months[(m - 1).clamp(0, 11)];

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _data?.child.name ?? AppLocalizations.of(context)!.childHealth,
        ),
        backgroundColor: Colors.teal,
        actions: [
          IconButton(
            tooltip: 'Emergency card',
            icon: const Icon(Icons.emergency),
            onPressed:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder:
                        (_) =>
                            EmergencyHealthCardScreen(childId: widget.childId),
                  ),
                ),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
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
              AppLocalizations.of(context)!.failedToLoadHealth,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadData,
              icon: const Icon(Icons.refresh),
              label: Text(AppLocalizations.of(context)!.retry),
            ),
          ],
        ),
      );
    }

    final data = _data!;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _buildProfileHeader(data.child),
          const SizedBox(height: 8),
          for (final type in HealthRecordType.values)
            _buildSection(type, data.byType(type)),
        ],
      ),
    );
  }

  // ── Profile header ─────────────────────────────────────────────────────────

  Widget _buildProfileHeader(Child child) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.teal.shade600, Colors.teal.shade300],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Row(
        children: [
          CircleAvatar(
            radius: 40,
            backgroundImage: AssetImage(child.photoUrl),
            backgroundColor: Colors.white24,
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  child.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(
                    context,
                  )!.ageGender(child.age, child.gender),
                  style: const TextStyle(fontSize: 14, color: Colors.white70),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    AppLocalizations.of(
                      context,
                    )!.healthRecordsCount(_data!.records.length),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                // Vaccination count badge
                if (_data!.vaccinations.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.withAlpha(60),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.vaccines,
                          size: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${_data!.vaccinations.length} ${AppLocalizations.of(context)!.vaccinations.toLowerCase()}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                // Medication count badge
                if (_data!.medications.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.blue.withAlpha(60),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.medication,
                            size: 14,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${_data!.medications.length} ${AppLocalizations.of(context)!.medications.toLowerCase()}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                // Doctor notes count badge
                if (_data!.doctorNotes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.purple.withAlpha(60),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.note_alt,
                            size: 14,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${_data!.doctorNotes.length} ${AppLocalizations.of(context)!.doctorNotes.toLowerCase()}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Collapsible section per record type ────────────────────────────────────

  Widget _buildSection(HealthRecordType type, List<HealthRecord> records) {
    final l = AppLocalizations.of(context)!;
    final labels = _sectionLabels(l);
    final label = labels[type]!;
    final icon = _sectionIcons[type]!;
    final color = _sectionColors[type]!;
    final isExpanded = _expanded[type] ?? true;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 2,
        child: Column(
          children: [
            // Section header — tap to expand / collapse.
            InkWell(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              onTap: () => setState(() => _expanded[type] = !isExpanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: color.withAlpha(40),
                      child: Icon(icon, color: color, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '$label (${records.length})',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (_canEdit)
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        color: Colors.teal,
                        tooltip: '${l.add} $label',
                        onPressed: () => _openRecordForm(type),
                      ),
                    Icon(
                      isExpanded ? Icons.expand_less : Icons.expand_more,
                      color: Colors.grey,
                    ),
                  ],
                ),
              ),
            ),
            // Collapsible body.
            AnimatedCrossFade(
              firstChild: const SizedBox.shrink(),
              secondChild: _buildSectionBody(type, records),
              crossFadeState:
                  isExpanded
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 250),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionBody(HealthRecordType type, List<HealthRecord> records) {
    if (records.isEmpty) {
      final l = AppLocalizations.of(context)!;
      final labels = _sectionLabels(l);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          children: [
            const Divider(height: 1),
            const SizedBox(height: 16),
            Icon(
              _sectionIcons[type],
              size: 36,
              color: _sectionColors[type]!.withAlpha(80),
            ),
            const SizedBox(height: 8),
            Text(
              l.noRecordedYet(labels[type]!.toLowerCase()),
              style: TextStyle(color: Colors.grey[500]),
            ),
            const SizedBox(height: 8),
          ],
        ),
      );
    }

    // Allergies & illnesses render as a chip grid; others keep their tile layout.
    if (type == HealthRecordType.allergy || type == HealthRecordType.illness) {
      return _buildChipGrid(type, records);
    }

    return Column(
      children: [
        const Divider(height: 1),
        ...records.map((r) {
          if (type == HealthRecordType.vaccination) {
            return _buildVaccinationTile(r);
          }
          if (type == HealthRecordType.medication) {
            return _buildMedicationTile(r);
          }
          if (type == HealthRecordType.doctorNote) {
            return _buildDoctorNoteTile(r);
          }
          return _buildRecordTile(type, r);
        }),
        const SizedBox(height: 4),
      ],
    );
  }

  // ── Allergy / Illness chip grid ────────────────────────────────────────────

  Widget _buildChipGrid(HealthRecordType type, List<HealthRecord> records) {
    final color = _sectionColors[type]!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: records.map((r) => _buildHealthChip(type, r, color)).toList(),
      ),
    );
  }

  Widget _buildHealthChip(
    HealthRecordType type,
    HealthRecord record,
    Color color,
  ) {
    final hasDesc = record.description.isNotEmpty;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap:
            _canUpdate ? () => _openRecordForm(type, existing: record) : null,
        onLongPress: _canEdit ? () => _deleteRecord(record) : null,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 220),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: color.withAlpha(20),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withAlpha(60), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_sectionIcons[type], size: 16, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      record.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: color.withAlpha(220),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (hasDesc) ...[
                      const SizedBox(height: 1),
                      Text(
                        record.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecordTile(HealthRecordType type, HealthRecord record) {
    final color = _sectionColors[type]!;

    Widget tile = ListTile(
      leading: Icon(_sectionIcons[type], color: color, size: 22),
      title: Text(
        record.title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (record.description.isNotEmpty)
            Text(
              record.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          if (record.date != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                _formatDate(record.date!),
                style: TextStyle(color: Colors.grey[500], fontSize: 12),
              ),
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_canUpdate)
            IconButton(
              icon: Icon(Icons.edit_outlined, color: Colors.teal[300]),
              tooltip: 'Edit',
              onPressed: () => _openRecordForm(type, existing: record),
            ),
          if (_canEdit)
            IconButton(
              icon: Icon(Icons.delete_outline, color: Colors.grey[400]),
              tooltip: 'Delete',
              onPressed: () => _deleteRecord(record),
            ),
        ],
      ),
    );

    if (_canEdit) {
      tile = Dismissible(
        key: ValueKey(record.id ?? record.hashCode),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          color: Colors.red[400],
          child: const Icon(Icons.delete, color: Colors.white),
        ),
        confirmDismiss: (_) async {
          await _deleteRecord(record);
          return false;
        },
        child: tile,
      );
    }

    return tile;
  }

  /// Richer tile layout for medication records: shows medication name,
  /// dosage, frequency, and notes in a card with a blue accent.
  Widget _buildMedicationTile(HealthRecord record) {
    final info = MedicationInfo.parse(record.description);
    final hasDosage = info.dosage.isNotEmpty;
    final hasFrequency = info.frequency.isNotEmpty;

    Widget card = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 1,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap:
              _canUpdate
                  ? () => _openRecordForm(
                    HealthRecordType.medication,
                    existing: record,
                  )
                  : null,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // Pill icon badge
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.blue.withAlpha(30),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.medication,
                    color: Colors.blue,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                // Name + dosage / frequency
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      if (hasDosage || hasFrequency) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (hasDosage)
                              _medicationChip(
                                Icons.science_outlined,
                                info.dosage,
                              ),
                            if (hasFrequency)
                              _medicationChip(Icons.schedule, info.frequency),
                          ],
                        ),
                      ],
                      if (info.notes.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          info.notes,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (_canEdit) {
      card = Dismissible(
        key: ValueKey(record.id ?? record.hashCode),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          color: Colors.red[400],
          child: const Icon(Icons.delete, color: Colors.white),
        ),
        confirmDismiss: (_) async {
          await _deleteRecord(record);
          return false;
        },
        child: card,
      );
    }

    return card;
  }

  Widget _medicationChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.blue.withAlpha(20),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.blue[600]),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.blue[700],
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  /// Richer tile layout for doctor notes: shows visit title, date badge,
  /// description, and a timeline-style left accent.
  Widget _buildDoctorNoteTile(HealthRecord record) {
    Widget card = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Timeline accent bar
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: Colors.purple,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            // Card body
            Expanded(
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 1,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap:
                      _canUpdate
                          ? () => _openRecordForm(
                            HealthRecordType.doctorNote,
                            existing: record,
                          )
                          : null,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        // Note icon badge
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.purple.withAlpha(30),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.note_alt,
                            color: Colors.purple,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        // Title + description
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                record.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              if (record.description.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  record.description,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Date badge
                        if (record.date != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.purple.withAlpha(25),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '${record.date!.day}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.purple,
                                  ),
                                ),
                                Text(
                                  _shortMonth(record.date!.month),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.purple[700],
                                  ),
                                ),
                                Text(
                                  '${record.date!.year}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.purple[700],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (_canEdit) {
      card = Dismissible(
        key: ValueKey(record.id ?? record.hashCode),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          color: Colors.red[400],
          child: const Icon(Icons.delete, color: Colors.white),
        ),
        confirmDismiss: (_) async {
          await _deleteRecord(record);
          return false;
        },
        child: card,
      );
    }

    return card;
  }

  /// Richer tile layout for vaccination records: shows vaccine name, date,
  /// and notes in a card with a green accent.
  Widget _buildVaccinationTile(HealthRecord record) {
    Widget card = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 1,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap:
              _canUpdate
                  ? () => _openRecordForm(
                    HealthRecordType.vaccination,
                    existing: record,
                  )
                  : null,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // Syringe icon badge
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.green.withAlpha(30),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.vaccines,
                    color: Colors.green,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                // Name + notes
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      if (record.description.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          record.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Date badge
                if (record.date != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.withAlpha(25),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '${record.date!.day}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                        Text(
                          _shortMonth(record.date!.month),
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.green[700],
                          ),
                        ),
                        Text(
                          '${record.date!.year}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.green[700],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    if (_canEdit) {
      card = Dismissible(
        key: ValueKey(record.id ?? record.hashCode),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          color: Colors.red[400],
          child: const Icon(Icons.delete, color: Colors.white),
        ),
        confirmDismiss: (_) async {
          await _deleteRecord(record);
          return false;
        },
        child: card,
      );
    }

    return card;
  }
}
