import 'dart:async';

import 'package:flutter/material.dart';

import '../models/doctor.dart';
import '../models/health_record.dart';
import '../services/api_client.dart';
import '../widgets/global_app_bar_actions.dart';
import '../widgets/service_scope.dart';
import 'add_edit_health_record_screen.dart';

class DoctorDashboardScreen extends StatefulWidget {
  const DoctorDashboardScreen({super.key});

  @override
  State<DoctorDashboardScreen> createState() => _DoctorDashboardScreenState();
}

class _DoctorDashboardScreenState extends State<DoctorDashboardScreen> {
  DoctorDashboardData? _data;
  DoctorProfile? _profile;
  final _search = TextEditingController();
  Timer? _statusPoller;
  bool _loading = true;
  String? _error;

  @override
  void dispose() {
    _statusPoller?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_data == null && _profile == null) _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final service = ServiceScope.of(context).doctorService;
      final data = await service.dashboard();
      if (!mounted) return;
      setState(() {
        _data = data;
        _profile = data.doctor;
      });
      _syncStatusPoller(data.doctor.status);
    } on ApiException catch (error) {
      try {
        final profile = await ServiceScope.of(context).doctorService.me();
        if (!mounted) return;
        setState(() {
          _profile = profile;
          if (profile.status != 'approved') {
            _data = null;
          }
        });
        _syncStatusPoller(profile.status);
      } catch (_) {
        if (!mounted) return;
        setState(() => _error = error.message);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _syncStatusPoller(String status) {
    if (status == 'pending_verification') {
      _statusPoller ??= Timer.periodic(const Duration(seconds: 6), (_) {
        if (!_loading && mounted) _load();
      });
      return;
    }

    _statusPoller?.cancel();
    _statusPoller = null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final profile = _profile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Doctor'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
          const GlobalAppBarActions(),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            if (_error != null) _Notice(message: _error!, isError: true),
            if (profile != null) _DoctorHeader(profile: profile),
            const SizedBox(height: 16),
            if (profile?.status == 'pending_verification')
              _PendingVerificationNotice(loading: _loading, onRefresh: _load)
            else if (profile?.status == 'rejected')
              _Notice(
                message:
                    profile?.rejectionReason ??
                    'Your doctor verification was rejected. Please contact support or upload documents again.',
                isError: true,
              )
            else if (_data != null) ...[
              _MetricRow(data: _data!),
              const SizedBox(height: 18),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search child by name',
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Assigned children',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              if (_filteredChildren.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.55,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'No approved child access yet. A parent must approve access before medical data appears here.',
                  ),
                )
              else
                for (final child in _filteredChildren)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _AssignedChildCard(child: child),
                  ),
              const SizedBox(height: 18),
              _RecentNotes(notes: _data!.recentNotes),
            ],
          ],
        ),
      ),
    );
  }

  List<DoctorAssignedChild> get _filteredChildren {
    final data = _data;
    if (data == null) return const [];
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return data.assignedChildren;
    return data.assignedChildren
        .where((child) => child.childName.toLowerCase().contains(query))
        .toList();
  }
}

class _DoctorHeader extends StatelessWidget {
  final DoctorProfile profile;

  const _DoctorHeader({required this.profile});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.64),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: scheme.primary,
            child: const Icon(Icons.medical_services, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    profile.specialization,
                    profile.clinicName,
                  ].whereType<String>().where((e) => e.isNotEmpty).join(' / '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: scheme.onPrimaryContainer),
                ),
              ],
            ),
          ),
          Chip(
            label: Text(profile.status.replaceAll('_', ' ')),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  final DoctorDashboardData data;

  const _MetricRow({required this.data});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _MetricTile(
            label: 'Children',
            value: '${data.assignedChildren.length}',
            icon: Icons.child_care,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MetricTile(
            label: 'Notes',
            value: '${data.recentNotes.length}',
            icon: Icons.note_alt_outlined,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MetricTile(
            label: 'Follow-ups',
            value: '${data.pendingFollowUps.length}',
            icon: Icons.event_repeat,
          ),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: scheme.primary),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

class _AssignedChildCard extends StatelessWidget {
  final DoctorAssignedChild child;

  const _AssignedChildCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.person)),
        title: Text(child.childName),
        subtitle: Text(
          child.allowedCategories.isEmpty
              ? 'Medical access approved'
              : child.allowedCategories.join(', '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap:
            () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => DoctorChildMedicalProfileScreen(child: child),
              ),
            ),
      ),
    );
  }
}

class _RecentNotes extends StatelessWidget {
  final List<Map<String, dynamic>> notes;

  const _RecentNotes({required this.notes});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Recent notes',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        if (notes.isEmpty)
          const Text('No doctor notes yet.')
        else
          for (final note in notes.take(5))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.note_alt_outlined),
              title: Text((note['title'] as String?) ?? 'Doctor note'),
              subtitle: Text((note['child_name'] as String?) ?? ''),
            ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  final String message;
  final bool isError;

  const _Notice({required this.message, this.isError = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError ? scheme.errorContainer : scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        message,
        style: TextStyle(
          color:
              isError ? scheme.onErrorContainer : scheme.onSecondaryContainer,
        ),
      ),
    );
  }
}

class _PendingVerificationNotice extends StatelessWidget {
  final bool loading;
  final VoidCallback onRefresh;

  const _PendingVerificationNotice({
    required this.loading,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Your doctor account is waiting for verification. Status refreshes automatically after approval.',
              style: TextStyle(color: scheme.onSecondaryContainer),
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: loading ? null : onRefresh,
            icon:
                loading
                    ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.refresh, size: 18),
            label: const Text('Check'),
          ),
        ],
      ),
    );
  }
}

class DoctorChildMedicalProfileScreen extends StatefulWidget {
  final DoctorAssignedChild child;

  const DoctorChildMedicalProfileScreen({super.key, required this.child});

  @override
  State<DoctorChildMedicalProfileScreen> createState() =>
      _DoctorChildMedicalProfileScreenState();
}

class _DoctorChildMedicalProfileScreenState
    extends State<DoctorChildMedicalProfileScreen> {
  Map<String, dynamic>? _summary;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = await ServiceScope.of(
        context,
      ).doctorService.childMedicalProfile(widget.child.childId);
      if (!mounted) return;
      setState(() => _summary = summary);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addNote() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder:
            (_) => DoctorNoteEditorScreen(
              childId: widget.child.childId,
              childName: widget.child.childName,
            ),
      ),
    );
    if (created == true) _load();
  }

  Future<void> _editNote(Map<String, dynamic> note) async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder:
            (_) => DoctorNoteEditorScreen(
              childId: widget.child.childId,
              childName: widget.child.childName,
              existingNote: note,
            ),
      ),
    );
    if (updated == true) _load();
  }

  Future<void> _openHealthRecordForm(
    HealthRecordType type, {
    Map<String, dynamic>? row,
  }) async {
    final existing = row == null ? null : _recordFromBackendRow(row, type);
    final result = await Navigator.push<HealthRecord>(
      context,
      MaterialPageRoute(
        builder:
            (_) => AddEditHealthRecordScreen(
              childId: widget.child.childId,
              existing: existing,
              initialType: type,
              allowWithoutLocalPermission: true,
            ),
      ),
    );
    if (!mounted || result == null) return;

    try {
      final service = ServiceScope.of(context).doctorService;
      final recordId = _remoteHealthRecordId(existing);
      if (recordId == null) {
        await service.createChildHealthRecord(
          childId: widget.child.childId,
          record: result,
        );
      } else {
        await service.updateChildHealthRecord(
          childId: widget.child.childId,
          recordId: recordId,
          record: result,
        );
      }
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString()), backgroundColor: Colors.red),
      );
    }
  }

  bool _canEditType(HealthRecordType type) {
    final allowed = widget.child.allowedCategories;
    if (allowed.isEmpty) return true;
    final category = switch (type) {
      HealthRecordType.allergy => 'allergies',
      HealthRecordType.medication => 'medications',
      HealthRecordType.vaccination => 'vaccinations',
      HealthRecordType.illness => 'doctor_notes',
      HealthRecordType.doctorNote => 'doctor_notes',
    };
    return allowed.contains(category);
  }

  HealthRecord _recordFromBackendRow(
    Map<String, dynamic> row,
    HealthRecordType fallbackType,
  ) {
    final recordId = _asInt(row['id']);
    final type = _healthTypeFromBackend(
      (row['record_type'] ?? row['recordType'])?.toString() ?? '',
      fallbackType,
    );
    return HealthRecord(
      id: recordId,
      childId: widget.child.childId,
      type: type,
      title: ((row['title'] as String?) ?? 'Medical record').trim(),
      description: ((row['description'] as String?) ?? '').trim(),
      date: _parseDate((row['date'] as String?) ?? ''),
      syncStatus: SyncStatus.synced,
      remoteId: recordId == null ? null : 'health:$recordId',
      createdAt:
          _parseDate(
            (row['created_at'] ?? row['createdAt'])?.toString() ?? '',
          ) ??
          DateTime.now(),
      updatedAt:
          _parseDate(
            (row['updated_at'] ?? row['updatedAt'])?.toString() ?? '',
          ) ??
          DateTime.now(),
    );
  }

  int? _remoteHealthRecordId(HealthRecord? record) {
    final remoteId = record?.remoteId;
    if (remoteId == null || !remoteId.startsWith('health:')) return null;
    return int.tryParse(remoteId.substring('health:'.length));
  }

  HealthRecordType _healthTypeFromBackend(
    String value,
    HealthRecordType fallback,
  ) {
    switch (value) {
      case 'allergy':
        return HealthRecordType.allergy;
      case 'medication':
        return HealthRecordType.medication;
      case 'vaccination':
        return HealthRecordType.vaccination;
      case 'illness':
      case 'diagnosis':
      case 'diagnoses':
        return HealthRecordType.illness;
      default:
        return fallback;
    }
  }

  int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  DateTime? _parseDate(String value) {
    if (value.trim().isEmpty) return null;
    return DateTime.tryParse(value);
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return Scaffold(
      appBar: AppBar(title: Text(widget.child.childName)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addNote,
        icon: const Icon(Icons.add),
        label: const Text('Note'),
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                  children: [
                    if (_error != null)
                      _Notice(message: _error!, isError: true),
                    _MedicalSection(
                      title: 'Allergies',
                      rows: (summary?['allergies'] as List? ?? const []),
                      onAdd:
                          _canEditType(HealthRecordType.allergy)
                              ? () => _openHealthRecordForm(
                                HealthRecordType.allergy,
                              )
                              : null,
                      onTap:
                          _canEditType(HealthRecordType.allergy)
                              ? (row) => _openHealthRecordForm(
                                HealthRecordType.allergy,
                                row: row,
                              )
                              : null,
                    ),
                    _MedicalSection(
                      title: 'Medications',
                      rows: (summary?['medications'] as List? ?? const []),
                      onAdd:
                          _canEditType(HealthRecordType.medication)
                              ? () => _openHealthRecordForm(
                                HealthRecordType.medication,
                              )
                              : null,
                      onTap:
                          _canEditType(HealthRecordType.medication)
                              ? (row) => _openHealthRecordForm(
                                HealthRecordType.medication,
                                row: row,
                              )
                              : null,
                    ),
                    _MedicalSection(
                      title: 'Vaccinations',
                      rows: (summary?['vaccinations'] as List? ?? const []),
                      onAdd:
                          _canEditType(HealthRecordType.vaccination)
                              ? () => _openHealthRecordForm(
                                HealthRecordType.vaccination,
                              )
                              : null,
                      onTap:
                          _canEditType(HealthRecordType.vaccination)
                              ? (row) => _openHealthRecordForm(
                                HealthRecordType.vaccination,
                                row: row,
                              )
                              : null,
                    ),
                    _MedicalSection(
                      title: 'Diagnoses',
                      rows: (summary?['diagnoses'] as List? ?? const []),
                      onAdd:
                          _canEditType(HealthRecordType.illness)
                              ? () => _openHealthRecordForm(
                                HealthRecordType.illness,
                              )
                              : null,
                      onTap:
                          _canEditType(HealthRecordType.illness)
                              ? (row) => _openHealthRecordForm(
                                HealthRecordType.illness,
                                row: row,
                              )
                              : null,
                    ),
                    _MedicalSection(
                      title: 'Doctor notes',
                      rows: (summary?['doctorNotes'] as List? ?? const []),
                      onAdd: _addNote,
                      onTap: _editNote,
                    ),
                    _MedicalSection(
                      title: 'Medical files',
                      rows: (summary?['medicalFiles'] as List? ?? const []),
                    ),
                  ],
                ),
              ),
    );
  }
}

class _MedicalSection extends StatelessWidget {
  final String title;
  final List rows;
  final VoidCallback? onAdd;
  final ValueChanged<Map<String, dynamic>>? onTap;

  const _MedicalSection({
    required this.title,
    required this.rows,
    this.onAdd,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (onAdd != null)
                  IconButton(
                    tooltip: 'Add $title',
                    onPressed: onAdd,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (rows.isEmpty)
              const Text('No records.')
            else
              for (final item in rows.take(6)) _buildRow(item),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(Object item) {
    final row =
        item is Map ? item.cast<String, dynamic>() : <String, dynamic>{};
    final title =
        (row['title'] as String?) ?? (row['file_name'] as String?) ?? 'Record';
    final subtitle =
        (row['description'] as String?) ??
        (row['diagnosis'] as String?) ??
        (row['treatment_plan'] as String?) ??
        (row['file_type'] as String?) ??
        '';

    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(title),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      trailing: onTap == null ? null : const Icon(Icons.edit_outlined),
      onTap: onTap == null ? null : () => onTap!(row),
    );
  }
}

class DoctorNoteEditorScreen extends StatefulWidget {
  final int childId;
  final String childName;
  final Map<String, dynamic>? existingNote;

  const DoctorNoteEditorScreen({
    super.key,
    required this.childId,
    required this.childName,
    this.existingNote,
  });

  @override
  State<DoctorNoteEditorScreen> createState() => _DoctorNoteEditorScreenState();
}

class _DoctorNoteEditorScreenState extends State<DoctorNoteEditorScreen> {
  late final TextEditingController _title;
  late final TextEditingController _symptoms;
  late final TextEditingController _diagnosis;
  late final TextEditingController _treatment;
  late final TextEditingController _recommendations;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.existingNote != null;

  @override
  void initState() {
    super.initState();
    final note = widget.existingNote;
    _title = TextEditingController(text: _noteValue(note, const ['title']));
    _symptoms = TextEditingController(
      text: _noteValue(note, const ['symptoms']),
    );
    _diagnosis = TextEditingController(
      text: _noteValue(note, const ['diagnosis']),
    );
    _treatment = TextEditingController(
      text: _noteValue(note, const ['treatment_plan', 'treatmentPlan']),
    );
    _recommendations = TextEditingController(
      text: _noteValue(note, const ['recommendations']),
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _symptoms.dispose();
    _diagnosis.dispose();
    _treatment.dispose();
    _recommendations.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'Title is required.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final service = ServiceScope.of(context).doctorService;
      final noteId = _noteId;
      if (_isEdit && noteId != null) {
        await service.updateNote(
          noteId: noteId,
          title: _title.text.trim(),
          symptoms: _symptoms.text.trim(),
          diagnosis: _diagnosis.text.trim(),
          treatmentPlan: _treatment.text.trim(),
          recommendations: _recommendations.text.trim(),
        );
      } else {
        await service.createNote(
          childId: widget.childId,
          title: _title.text.trim(),
          symptoms: _symptoms.text.trim(),
          diagnosis: _diagnosis.text.trim(),
          treatmentPlan: _treatment.text.trim(),
          recommendations: _recommendations.text.trim(),
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  int? get _noteId {
    final value = widget.existingNote?['id'];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  String _noteValue(Map<String, dynamic>? note, List<String> keys) {
    if (note == null) return '';
    for (final key in keys) {
      final value = note[key];
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty && text != 'null') return text;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEdit
              ? 'Edit note for ${widget.childName}'
              : 'Note for ${widget.childName}',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null) _Notice(message: _error!, isError: true),
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          TextField(
            controller: _symptoms,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Symptoms'),
          ),
          TextField(
            controller: _diagnosis,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Diagnosis'),
          ),
          TextField(
            controller: _treatment,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(labelText: 'Treatment plan'),
          ),
          TextField(
            controller: _recommendations,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Recommendations'),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_outlined),
            label:
                _saving
                    ? const Text('Saving...')
                    : Text(_isEdit ? 'Update doctor note' : 'Save doctor note'),
          ),
        ],
      ),
    );
  }
}
