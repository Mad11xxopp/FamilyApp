import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../l10n/app_localizations.dart';
import '../models/health_record.dart';
import '../services/health_service.dart';
import '../widgets/service_scope.dart';

/// Full-page form for creating or editing a [HealthRecord].
///
/// **Add mode** — pass [childId] only.  The user picks a record type, fills in
/// the title / description / date, and taps Save.
///
/// **Edit mode** — pass an [existing] record.  All fields are pre-populated and
/// the type chip is locked so the category cannot change after creation.
///
/// On save the screen pops with the constructed [HealthRecord] as the result:
/// ```dart
/// final record = await Navigator.push<HealthRecord>(
///   context,
///   MaterialPageRoute(
///     builder: (_) => AddEditHealthRecordScreen(childId: child.id!),
///   ),
/// );
/// ```
class AddEditHealthRecordScreen extends StatefulWidget {
  /// Required in add mode; ignored in edit mode (taken from [existing]).
  final int? childId;

  /// When non-null the form opens in **edit** mode with values pre-filled.
  final HealthRecord? existing;

  /// Initial category for add mode.
  final HealthRecordType? initialType;

  /// Used by doctor-only flows that save through backend doctor endpoints.
  final bool allowWithoutLocalPermission;

  const AddEditHealthRecordScreen({
    super.key,
    this.childId,
    this.existing,
    this.initialType,
    this.allowWithoutLocalPermission = false,
  }) : assert(
         childId != null || existing != null,
         'Provide childId (add) or existing record (edit).',
       );

  bool get isEdit => existing != null;

  @override
  State<AddEditHealthRecordScreen> createState() =>
      _AddEditHealthRecordScreenState();
}

class _AddEditHealthRecordScreenState extends State<AddEditHealthRecordScreen> {
  final _formKey = GlobalKey<FormState>();

  late HealthRecordType _selectedType;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _dosageCtrl;
  late final TextEditingController _frequencyCtrl;
  late final TextEditingController _medNotesCtrl;
  DateTime? _selectedDate;

  static const _frequencyOptions = [
    'Once daily',
    'Twice daily',
    'Three times daily',
    'Every morning',
    'Every evening',
    'As needed',
    'Weekly',
    'Other',
  ];

  // ── Metadata per record type ─────────────────────────────────────────────

  Map<HealthRecordType, String> _typeLabels(AppLocalizations l) => {
    HealthRecordType.allergy: l.allergy,
    HealthRecordType.medication: l.medication,
    HealthRecordType.illness: l.illness,
    HealthRecordType.vaccination: l.vaccination,
    HealthRecordType.doctorNote: l.doctorNote,
  };

  static const _typeIcons = {
    HealthRecordType.allergy: Icons.warning_amber_rounded,
    HealthRecordType.medication: Icons.medication,
    HealthRecordType.illness: Icons.local_hospital,
    HealthRecordType.vaccination: Icons.vaccines,
    HealthRecordType.doctorNote: Icons.note_alt,
  };

  static const _typeColors = {
    HealthRecordType.allergy: Colors.orange,
    HealthRecordType.medication: Colors.blue,
    HealthRecordType.illness: Colors.red,
    HealthRecordType.vaccination: Colors.green,
    HealthRecordType.doctorNote: Colors.purple,
  };

  /// Placeholder hint per type so the user knows what kind of title to enter.
  Map<HealthRecordType, String> _titleHints(AppLocalizations l) => {
    HealthRecordType.allergy: l.allergyHint,
    HealthRecordType.medication: l.medicationHint,
    HealthRecordType.illness: l.illnessHint,
    HealthRecordType.vaccination: l.vaccinationHint,
    HealthRecordType.doctorNote: l.doctorNoteHint,
  };

  Map<HealthRecordType, String> _descHints(AppLocalizations l) => {
    HealthRecordType.allergy: l.allergyDetails,
    HealthRecordType.medication: l.medicationDetails,
    HealthRecordType.illness: l.illnessDetails,
    HealthRecordType.vaccination: l.vaccinationDetails,
    HealthRecordType.doctorNote: l.doctorNoteDetails,
  };

  /// Types that should show a date picker.
  bool get _usesDate =>
      _selectedType == HealthRecordType.vaccination ||
      _selectedType == HealthRecordType.doctorNote;

  /// Whether the selected type is a vaccination (extra fields & validation).
  bool get _isVaccination => _selectedType == HealthRecordType.vaccination;

  /// Whether the selected type is a medication (dosage/frequency fields).
  bool get _isMedication => _selectedType == HealthRecordType.medication;

  /// Whether the selected type is a doctor note (date required).
  bool get _isDoctorNote => _selectedType == HealthRecordType.doctorNote;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _selectedType = e?.type ?? widget.initialType ?? HealthRecordType.allergy;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _selectedDate = e?.date;

    // For medications, parse structured description into separate fields.
    if (e != null && e.type == HealthRecordType.medication) {
      final info = MedicationInfo.parse(e.description);
      _dosageCtrl = TextEditingController(text: info.dosage);
      _frequencyCtrl = TextEditingController(text: info.frequency);
      _medNotesCtrl = TextEditingController(text: info.notes);
      _descCtrl = TextEditingController(text: e.description);
    } else {
      _dosageCtrl = TextEditingController();
      _frequencyCtrl = TextEditingController();
      _medNotesCtrl = TextEditingController();
      _descCtrl = TextEditingController(text: e?.description ?? '');
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _dosageCtrl.dispose();
    _frequencyCtrl.dispose();
    _medNotesCtrl.dispose();
    super.dispose();
  }

  bool _permissionChecked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_permissionChecked) {
      _permissionChecked = true;
      if (widget.allowWithoutLocalPermission) return;
      final roles = ServiceScope.of(context).roles;
      // Add mode requires editHealth; edit mode requires at least updateHealth.
      final allowed =
          widget.isEdit
              ? roles.can(Permission.updateHealth)
              : roles.can(Permission.editHealth);
      if (!allowed) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context)!.noPermission),
                backgroundColor: Colors.red,
              ),
            );
            Navigator.of(context).pop();
          }
        });
      }
    }
  }

  // ── Save ───────────────────────────────────────────────────────────────────

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    // Ensure a valid child is associated with this record.
    final childId = widget.existing?.childId ?? widget.childId;
    if (childId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.noChildSelected),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Vaccination and doctor note require a date.
    if ((_isVaccination || _isDoctorNote) && _selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isVaccination
                ? AppLocalizations.of(context)!.pickVaccineDateRequired
                : AppLocalizations.of(context)!.pickVisitDateRequired,
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final now = DateTime.now();

    // Build description — for medications, encode structured fields.
    final description =
        _isMedication
            ? MedicationInfo.encode(
              _dosageCtrl.text.trim(),
              _frequencyCtrl.text.trim(),
              _medNotesCtrl.text.trim(),
            )
            : _descCtrl.text.trim();

    if (widget.isEdit) {
      final updated = widget.existing!.copyWith(
        title: _titleCtrl.text.trim(),
        description: description,
        date: _usesDate ? (_selectedDate ?? now) : null,
        updatedAt: now,
      );
      Navigator.pop(context, updated);
    } else {
      final record = HealthRecord(
        childId: childId,
        type: _selectedType,
        title: _titleCtrl.text.trim(),
        description: description,
        date: _usesDate ? (_selectedDate ?? now) : null,
        createdAt: now,
        updatedAt: now,
      );
      Navigator.pop(context, record);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? l.editHealthRecord : l.newHealthRecord),
        backgroundColor: Colors.teal,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
            children: [
              // ── Type selector ──────────────────────────────────────────────────────
              Text(
                l.category,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              _buildTypeChips(),
              const SizedBox(height: 24),

              // ── Title ──────────────────────────────────────────────────
              TextFormField(
                controller: _titleCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText:
                      _isVaccination
                          ? l.vaccineName
                          : _isMedication
                          ? l.medicationName
                          : _isDoctorNote
                          ? l.visitTitle
                          : l.titleLabel,
                  hintText: _titleHints(l)[_selectedType],
                  prefixIcon: Icon(
                    _typeIcons[_selectedType],
                    color: _typeColors[_selectedType],
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return _isVaccination
                        ? l.pleaseEnterVaccineName
                        : _isMedication
                        ? l.pleaseEnterMedicationName
                        : _isDoctorNote
                        ? l.pleaseEnterVisitTitle
                        : l.pleaseEnterATitle;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // ── Date picker (shown for vaccinations & doctor notes) ────
              if (_usesDate) ...[
                _buildDateField(),
                if (_isVaccination && _selectedDate == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, left: 4),
                    child: Text(
                      l.dateRequiredVaccinations,
                      style: TextStyle(color: Colors.orange[700], fontSize: 12),
                    ),
                  ),
                if (_isDoctorNote && _selectedDate == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, left: 4),
                    child: Text(
                      l.dateRequiredDoctorNotes,
                      style: TextStyle(color: Colors.orange[700], fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 20),
              ],

              // ── Medication fields (dosage, frequency, notes) ──────────
              if (_isMedication) ..._buildMedicationFields(),

              // ── Description (hidden for medications — replaced by fields above)
              if (!_isMedication)
                TextFormField(
                  controller: _descCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText:
                        _isVaccination
                            ? l.notes
                            : _isDoctorNote
                            ? l.visitNotes
                            : l.detailsLabel,
                    hintText: _descHints(l)[_selectedType],
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (v) {
                    if (_isDoctorNote && (v == null || v.trim().isEmpty)) {
                      return l.pleaseAddVisitNotes;
                    }
                    return null;
                  },
                ),
              const SizedBox(height: 28),

              // ── Save button ────────────────────────────────────────────
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: _save,
                  icon: Icon(widget.isEdit ? Icons.check : Icons.add),
                  label: Text(widget.isEdit ? l.updateRecord : l.saveRecord),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Type chip selector ─────────────────────────────────────────────────────

  Widget _buildTypeChips() {
    final l = AppLocalizations.of(context)!;
    final labels = _typeLabels(l);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children:
          HealthRecordType.values.map((type) {
            final selected = _selectedType == type;
            final color = _typeColors[type]!;
            final locked = widget.isEdit;

            return ChoiceChip(
              avatar: Icon(
                _typeIcons[type],
                size: 18,
                color: selected ? Colors.white : color,
              ),
              label: Text(labels[type]!),
              selected: selected,
              selectedColor: color,
              backgroundColor: color.withAlpha(25),
              labelStyle: TextStyle(
                color: selected ? Colors.white : color,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
              ),
              onSelected:
                  locked
                      ? null
                      : (val) {
                        if (val) setState(() => _selectedType = type);
                      },
            );
          }).toList(),
    );
  }

  // ── Date field ─────────────────────────────────────────────────────────────

  Widget _buildDateField() {
    final l = AppLocalizations.of(context)!;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _pickDate,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: l.date,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          suffixIcon: const Icon(Icons.calendar_today),
        ),
        child: Text(
          _selectedDate != null ? _formatDate(_selectedDate!) : l.tapToPickDate,
          style: TextStyle(
            color: _selectedDate != null ? null : Colors.grey[500],
            fontSize: 15,
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  String _formatDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // ── Medication-specific fields ─────────────────────────────────────────────

  List<Widget> _buildMedicationFields() {
    final l = AppLocalizations.of(context)!;
    return [
      // Dosage
      TextFormField(
        controller: _dosageCtrl,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: l.dosage,
          hintText: l.dosageHint,
          prefixIcon: Icon(Icons.science_outlined, color: Colors.blue[400]),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      const SizedBox(height: 16),

      // Frequency — dropdown-style with autocomplete feel
      DropdownButtonFormField<String>(
        initialValue:
            _frequencyOptions.contains(_frequencyCtrl.text)
                ? _frequencyCtrl.text
                : (_frequencyCtrl.text.isNotEmpty ? null : null),
        decoration: InputDecoration(
          labelText: l.frequency,
          hintText: l.howOften,
          prefixIcon: Icon(Icons.schedule, color: Colors.blue[400]),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        items:
            _frequencyOptions
                .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                .toList(),
        onChanged: (v) {
          if (v != null) _frequencyCtrl.text = v;
        },
      ),
      // If the existing value isn't in the list, show a text field
      if (_frequencyCtrl.text.isNotEmpty &&
          !_frequencyOptions.contains(_frequencyCtrl.text)) ...[
        const SizedBox(height: 12),
        TextFormField(
          controller: _frequencyCtrl,
          decoration: InputDecoration(
            labelText: l.customFrequency,
            prefixIcon: Icon(Icons.edit, color: Colors.blue[400]),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
      const SizedBox(height: 16),

      // Additional notes for medication
      TextFormField(
        controller: _medNotesCtrl,
        textCapitalization: TextCapitalization.sentences,
        maxLines: 3,
        decoration: InputDecoration(
          labelText: l.additionalNotes,
          hintText: l.prescriberHint,
          alignLabelWithHint: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      const SizedBox(height: 4),
    ];
  }
}
