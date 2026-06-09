import 'package:flutter/material.dart';

import '../models/child.dart';
import '../models/doctor.dart';
import '../widgets/service_scope.dart';

class DoctorAccessManagementScreen extends StatefulWidget {
  const DoctorAccessManagementScreen({super.key});

  @override
  State<DoctorAccessManagementScreen> createState() =>
      _DoctorAccessManagementScreenState();
}

class _DoctorAccessManagementScreenState
    extends State<DoctorAccessManagementScreen> {
  static const _categoryLabels = <String, String>{
    'allergies': 'Allergies',
    'medications': 'Medications',
    'vaccinations': 'Vaccines',
    'doctor_notes': 'Notes',
    'documents': 'Documents',
    'emergency_contacts': 'Emergency',
  };

  final Set<String> _selectedCategories = {..._categoryLabels.keys};
  final ScrollController _scrollController = ScrollController(
    keepScrollOffset: false,
  );
  final TextEditingController _doctorEmailController = TextEditingController();
  final TextEditingController _licenseController = TextEditingController();
  List<DoctorAccessRequest> _requests = const [];
  List<Map<String, dynamic>> _children = const [];
  List<DoctorDirectoryEntry> _doctors = const [];
  int? _selectedChildId;
  int? _selectedDoctorId;
  int _durationDays = 30;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _doctorDirectoryError;

  @override
  void dispose() {
    _scrollController.dispose();
    _doctorEmailController.dispose();
    _licenseController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loading && _requests.isEmpty) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _doctorDirectoryError = null;
    });
    final service = ServiceScope.of(context).doctorService;
    var children = _children;
    var doctors = _doctors;
    var requests = _requests;
    String? loadError;
    String? doctorDirectoryError;

    try {
      children = await _loadChildrenForGrant();
    } catch (error) {
      loadError = error.toString();
    }

    try {
      doctors = await service.doctorDirectory();
    } catch (error) {
      doctors = const [];
      doctorDirectoryError =
          'Doctor list is not available yet. You can type doctor email or license manually. $error';
    }

    try {
      requests = await service.parentAccessList();
    } catch (error) {
      loadError ??= error.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }

    if (!mounted) return;
    final selectedChildStillExists = children.any(
      (child) => (child['id'] as num?)?.toInt() == _selectedChildId,
    );
    final selectedDoctorStillExists = doctors.any(
      (doctor) => doctor.id == _selectedDoctorId,
    );
    setState(() {
      _children = children;
      _doctors = doctors;
      _requests = requests;
      _error = loadError;
      _doctorDirectoryError = doctorDirectoryError;
      _selectedChildId =
          selectedChildStillExists
              ? _selectedChildId
              : children.isEmpty
              ? null
              : (children.first['id'] as num?)?.toInt();
      _selectedDoctorId = selectedDoctorStillExists ? _selectedDoctorId : null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(0);
    });
  }

  Future<List<Map<String, dynamic>>> _loadChildrenForGrant() async {
    final locator = ServiceScope.of(context);
    final backendChildren = await locator.doctorService.familyChildren();
    final currentFamilyId = locator.roles.currentMember?.familyId;
    final localChildren =
        currentFamilyId == null
            ? const <Child>[]
            : await locator.childRepo.getVisibleForFamily(currentFamilyId);

    final merged = <Map<String, dynamic>>[];
    final seenNames = <String>{};
    for (final child in backendChildren) {
      final name = ((child['name'] as String?) ?? '').trim();
      if (name.isNotEmpty) seenNames.add(name.toLowerCase());
      merged.add({...child, 'source': 'backend'});
    }

    for (final child in localChildren) {
      final name = child.name.trim();
      if (name.isEmpty || seenNames.contains(name.toLowerCase())) continue;
      final localId = child.id;
      if (localId == null) continue;
      merged.add({
        'id': -localId,
        'localChildId': localId,
        'name': child.name,
        'first_name': child.name,
        'birth_year': child.age <= 0 ? null : DateTime.now().year - child.age,
        'source': 'local',
      });
    }

    merged.sort((a, b) {
      final an = (a['name'] as String? ?? '').toLowerCase();
      final bn = (b['name'] as String? ?? '').toLowerCase();
      return an.compareTo(bn);
    });
    return merged;
  }

  Future<void> _grantAccess() async {
    final childId = _selectedChildId;
    final doctor = _selectedDoctor;
    if (childId == null) {
      setState(() => _error = 'Add a child to this family first.');
      return;
    }
    final manualEmail = _doctorEmailController.text.trim();
    final manualLicense = _licenseController.text.trim();
    if (doctor == null && manualEmail.isEmpty && manualLicense.isEmpty) {
      setState(
        () => _error = 'Select a doctor account or enter doctor email/license.',
      );
      return;
    }
    if (doctor != null && !doctor.isApproved) {
      setState(() => _error = 'Selected doctor is not approved yet.');
      return;
    }
    if (_selectedCategories.isEmpty) {
      setState(() => _error = 'Select at least one medical category.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final child = _selectedChild;
      await ServiceScope.of(context).doctorService.grantAccess(
        childId: childId,
        childName: (child?['name'] as String?)?.trim(),
        childFirstName: (child?['first_name'] as String?)?.trim(),
        childLastName: (child?['last_name'] as String?)?.trim(),
        childBirthYear: (child?['birth_year'] as num?)?.toInt(),
        doctorEmail:
            doctor?.email ?? (manualEmail.isEmpty ? null : manualEmail),
        medicalLicenseNumber:
            doctor?.medicalLicenseNumber ??
            (manualLicense.isEmpty ? null : manualLicense),
        allowedCategories: _selectedCategories.toList(),
        expiresAt:
            _durationDays <= 0
                ? null
                : DateTime.now().add(Duration(days: _durationDays)),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Doctor access granted.')));
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  DoctorDirectoryEntry? get _selectedDoctor {
    for (final doctor in _doctors) {
      if (doctor.id == _selectedDoctorId) return doctor;
    }
    return null;
  }

  Map<String, dynamic>? get _selectedChild {
    for (final child in _children) {
      if ((child['id'] as num?)?.toInt() == _selectedChildId) return child;
    }
    return null;
  }

  Future<void> _approve(DoctorAccessRequest request) async {
    await ServiceScope.of(context).doctorService.approveAccess(
      accessId: request.id,
      allowedCategories:
          request.allowedCategories.isEmpty
              ? _selectedCategories.toList()
              : request.allowedCategories,
      expiresAt: DateTime.now().add(const Duration(days: 30)),
    );
    await _load();
  }

  Future<void> _reject(DoctorAccessRequest request) async {
    await ServiceScope.of(context).doctorService.rejectAccess(request.id);
    await _load();
  }

  Future<void> _revoke(DoctorAccessRequest request) async {
    await ServiceScope.of(context).doctorService.revokeAccess(request.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pending =
        _requests.where((item) => item.status == 'pending').toList();
    final active = _requests.where((item) => item.status != 'pending').toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Doctor access'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (_error != null) _InlineNotice(message: _error!, isError: true),
            _GrantAccessCard(
              children: _children,
              selectedChildId: _selectedChildId,
              onChildChanged:
                  (value) => setState(() => _selectedChildId = value),
              doctors: _doctors,
              selectedDoctorId: _selectedDoctorId,
              onDoctorChanged:
                  (value) => setState(() => _selectedDoctorId = value),
              doctorDirectoryError: _doctorDirectoryError,
              doctorEmailController: _doctorEmailController,
              licenseController: _licenseController,
              selectedCategories: _selectedCategories,
              onToggleCategory: (category) {
                setState(() {
                  if (_selectedCategories.contains(category)) {
                    _selectedCategories.remove(category);
                  } else {
                    _selectedCategories.add(category);
                  }
                });
              },
              durationDays: _durationDays,
              onDurationChanged:
                  (value) => setState(() => _durationDays = value ?? 30),
              saving: _saving,
              onGrant: _grantAccess,
              categoryLabels: _categoryLabels,
            ),
            const SizedBox(height: 18),
            _SectionTitle(title: 'Pending by family', count: pending.length),
            const SizedBox(height: 8),
            if (pending.isEmpty)
              _EmptyBox(
                text:
                    'No pending doctor requests for this family. You can grant access above.',
                color: scheme.surfaceContainerHighest,
              )
            else
              for (final request in pending)
                _AccessCard(
                  request: request,
                  onApprove: () => _approve(request),
                  onReject: () => _reject(request),
                ),
            const SizedBox(height: 18),
            _SectionTitle(title: 'Active and history', count: active.length),
            const SizedBox(height: 8),
            if (active.isEmpty)
              _EmptyBox(
                text: 'No doctor access has been granted yet.',
                color: scheme.surfaceContainerHighest,
              )
            else
              for (final request in active)
                _AccessCard(
                  request: request,
                  onRevoke:
                      request.status == 'approved'
                          ? () => _revoke(request)
                          : null,
                ),
          ],
        ),
      ),
    );
  }
}

class _GrantAccessCard extends StatelessWidget {
  final List<Map<String, dynamic>> children;
  final int? selectedChildId;
  final ValueChanged<int?> onChildChanged;
  final List<DoctorDirectoryEntry> doctors;
  final int? selectedDoctorId;
  final ValueChanged<int?> onDoctorChanged;
  final String? doctorDirectoryError;
  final TextEditingController doctorEmailController;
  final TextEditingController licenseController;
  final Set<String> selectedCategories;
  final ValueChanged<String> onToggleCategory;
  final int durationDays;
  final ValueChanged<int?> onDurationChanged;
  final bool saving;
  final VoidCallback onGrant;
  final Map<String, String> categoryLabels;

  const _GrantAccessCard({
    required this.children,
    required this.selectedChildId,
    required this.onChildChanged,
    required this.doctors,
    required this.selectedDoctorId,
    required this.onDoctorChanged,
    required this.doctorDirectoryError,
    required this.doctorEmailController,
    required this.licenseController,
    required this.selectedCategories,
    required this.onToggleCategory,
    required this.durationDays,
    required this.onDurationChanged,
    required this.saving,
    required this.onGrant,
    required this.categoryLabels,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final approvedDoctors =
        doctors.where((doctor) => doctor.isApproved).toList();
    final selectedChild = _selectedChild;
    final selectedDoctor = _selectedDoctor;
    final durationLabel = _durationLabel(durationDays);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.medical_information_outlined, color: scheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Grant doctor access',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _PickerTile(
              icon: Icons.child_care,
              label: 'Child in this family',
              value:
                  selectedChild == null
                      ? 'Select child'
                      : _childLabel(selectedChild),
              enabled: !saving && children.isNotEmpty,
              onTap: () => _pickChild(context),
            ),
            if (children.isEmpty) ...[
              const SizedBox(height: 8),
              const _InlineNotice(
                message:
                    'No children were found for this family. Add a child profile first.',
              ),
            ],
            const SizedBox(height: 10),
            if (doctorDirectoryError != null)
              _InlineNotice(message: doctorDirectoryError!, isError: true),
            if (doctors.isNotEmpty) ...[
              _PickerTile(
                icon: Icons.medical_services_outlined,
                label: 'Approved doctor account',
                value: selectedDoctor?.label ?? 'Select doctor account',
                enabled: !saving && approvedDoctors.isNotEmpty,
                onTap: () => _pickDoctor(context, approvedDoctors),
              ),
              if (approvedDoctors.isEmpty) ...[
                const SizedBox(height: 8),
                _InlineNotice(
                  message:
                      'Doctor accounts were found, but none are approved yet. '
                      'Approve a doctor as admin before granting access.',
                ),
              ],
              const SizedBox(height: 10),
            ],
            TextFormField(
              controller: doctorEmailController,
              enabled: !saving,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText:
                    doctors.isEmpty
                        ? 'Doctor email'
                        : 'Or enter doctor email manually',
                prefixIcon: const Icon(Icons.mail_outline),
              ),
              onChanged: (_) {
                if (selectedDoctorId != null) onDoctorChanged(null);
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: licenseController,
              enabled: !saving,
              decoration: const InputDecoration(
                labelText: 'Or medical license number',
                prefixIcon: Icon(Icons.workspace_premium_outlined),
              ),
              onChanged: (_) {
                if (selectedDoctorId != null) onDoctorChanged(null);
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children:
                  categoryLabels.entries
                      .map(
                        (entry) => FilterChip(
                          label: Text(entry.value),
                          selected: selectedCategories.contains(entry.key),
                          onSelected:
                              saving
                                  ? null
                                  : (_) => onToggleCategory(entry.key),
                        ),
                      )
                      .toList(),
            ),
            const SizedBox(height: 12),
            _PickerTile(
              icon: Icons.timer_outlined,
              label: 'Access duration',
              value: durationLabel,
              enabled: !saving,
              onTap: () => _pickDuration(context),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: saving ? null : onGrant,
                icon: const Icon(Icons.lock_open_outlined),
                label:
                    saving
                        ? const Text('Granting...')
                        : const Text('Grant access'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Map<String, dynamic>? get _selectedChild {
    for (final child in children) {
      if ((child['id'] as num?)?.toInt() == selectedChildId) return child;
    }
    return null;
  }

  DoctorDirectoryEntry? get _selectedDoctor {
    for (final doctor in doctors) {
      if (doctor.id == selectedDoctorId) return doctor;
    }
    return null;
  }

  String _childLabel(Map<String, dynamic> child) {
    final name = (child['name'] as String?) ?? 'Child';
    return child['source'] == 'local' ? '$name (local profile)' : name;
  }

  String _durationLabel(int value) {
    switch (value) {
      case 1:
        return 'One appointment / 1 day';
      case 7:
        return '7 days';
      case 30:
        return '30 days';
      case 0:
        return 'Unlimited until revoked';
      default:
        return '$value days';
    }
  }

  Future<void> _pickChild(BuildContext context) async {
    final value = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder:
          (context) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                const _SheetTitle(title: 'Select child'),
                for (final child in children)
                  ListTile(
                    leading: const Icon(Icons.child_care),
                    title: Text(_childLabel(child)),
                    selected: (child['id'] as num?)?.toInt() == selectedChildId,
                    onTap:
                        () => Navigator.pop(
                          context,
                          (child['id'] as num?)?.toInt(),
                        ),
                  ),
              ],
            ),
          ),
    );
    if (value != null) onChildChanged(value);
  }

  Future<void> _pickDoctor(
    BuildContext context,
    List<DoctorDirectoryEntry> approvedDoctors,
  ) async {
    final value = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder:
          (context) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                const _SheetTitle(title: 'Select doctor'),
                for (final doctor in approvedDoctors)
                  ListTile(
                    leading: const Icon(Icons.medical_services_outlined),
                    title: Text(doctor.fullName),
                    subtitle: Text(
                      [
                        if (doctor.specialization?.isNotEmpty == true)
                          doctor.specialization!,
                        if (doctor.clinicName?.isNotEmpty == true)
                          doctor.clinicName!,
                        doctor.email,
                      ].join(' / '),
                    ),
                    selected: doctor.id == selectedDoctorId,
                    onTap: () => Navigator.pop(context, doctor.id),
                  ),
              ],
            ),
          ),
    );
    onDoctorChanged(value);
    if (value != null) {
      doctorEmailController.clear();
      licenseController.clear();
    }
  }

  Future<void> _pickDuration(BuildContext context) async {
    final value = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder:
          (context) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                const _SheetTitle(title: 'Access duration'),
                for (final option in const [1, 7, 30, 0])
                  ListTile(
                    leading: const Icon(Icons.timer_outlined),
                    title: Text(_durationLabel(option)),
                    selected: option == durationDays,
                    onTap: () => Navigator.pop(context, option),
                  ),
              ],
            ),
          ),
    );
    if (value != null) onDurationChanged(value);
  }
}

class _PickerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool enabled;
  final VoidCallback onTap;

  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: const Icon(Icons.arrow_drop_down),
          enabled: enabled,
        ),
        child: Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: enabled ? null : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _SheetTitle extends StatelessWidget {
  final String title;

  const _SheetTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _AccessCard extends StatelessWidget {
  final DoctorAccessRequest request;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onRevoke;

  const _AccessCard({
    required this.request,
    this.onApprove,
    this.onReject,
    this.onRevoke,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
                    request.doctorName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Chip(
                  label: Text(request.status.replaceAll('_', ' ')),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [request.specialization, request.clinicName]
                  .whereType<String>()
                  .where((item) => item.isNotEmpty)
                  .join(' / '),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(
                  avatar: const Icon(Icons.home_outlined, size: 16),
                  label: Text(request.familyName ?? 'Current family'),
                  visualDensity: VisualDensity.compact,
                ),
                Chip(
                  avatar: const Icon(Icons.child_care, size: 16),
                  label: Text(request.childName),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              request.allowedCategories.isEmpty
                  ? 'Medical categories not selected yet'
                  : request.allowedCategories.join(', '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            if (onApprove != null || onReject != null || onRevoke != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  if (onReject != null)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onReject,
                        child: const Text('Reject'),
                      ),
                    ),
                  if (onReject != null && onApprove != null)
                    const SizedBox(width: 10),
                  if (onApprove != null)
                    Expanded(
                      child: FilledButton(
                        onPressed: onApprove,
                        child: const Text('Approve 30 days'),
                      ),
                    ),
                  if (onRevoke != null)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onRevoke,
                        icon: const Icon(Icons.link_off),
                        label: const Text('Revoke'),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final int count;

  const _SectionTitle({required this.title, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        Text('$count'),
      ],
    );
  }
}

class _EmptyBox extends StatelessWidget {
  final String text;
  final Color color;

  const _EmptyBox({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  final String message;
  final bool isError;

  const _InlineNotice({required this.message, this.isError = false});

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
