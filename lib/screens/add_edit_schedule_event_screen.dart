import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../models/schedule_event.dart';

/// A full-screen form for creating or editing a [ScheduleEvent].
///
/// Pass an existing [event] to enter **edit** mode; omit it for **add** mode.
/// Returns the built [ScheduleEvent] via `Navigator.pop` when the user saves.
class AddEditScheduleEventScreen extends StatefulWidget {
  final ScheduleEvent? event;
  final DateTime? initialDate;

  const AddEditScheduleEventScreen({super.key, this.event, this.initialDate});

  @override
  State<AddEditScheduleEventScreen> createState() =>
      _AddEditScheduleEventScreenState();
}

class _AddEditScheduleEventScreenState
    extends State<AddEditScheduleEventScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _participantCtrl;

  late DateTime _selectedDate;
  TimeOfDay? _selectedTime;
  String _selectedCategory = ScheduleEvent.categories.first;
  final List<String> _participants = [];

  /// Tracks whether the user has attempted to submit at least once.
  /// Non-form fields (time, participants) only show errors after this is true.
  bool _submitted = false;

  bool get _isEditing => widget.event != null;

  // ─── Validation helpers ────────────────────────────────────────────────────

  String? get _timeError {
    if (!_submitted) return null;
    return _selectedTime == null
        ? AppLocalizations.of(context)!.pleaseSelectTime
        : null;
  }

  String? get _participantsError {
    if (!_submitted) return null;
    return _participants.isEmpty
        ? AppLocalizations.of(context)!.addParticipant
        : null;
  }

  /// Returns true when every field is valid.
  bool _validateAll() {
    final formOk = _formKey.currentState!.validate();
    final timeOk = _selectedTime != null;
    final participantsOk = _participants.isNotEmpty;
    return formOk && timeOk && participantsOk;
  }

  @override
  void initState() {
    super.initState();

    final ev = widget.event;
    _titleCtrl = TextEditingController(text: ev?.title ?? '');
    _descCtrl = TextEditingController(text: ev?.description ?? '');
    _participantCtrl = TextEditingController();

    _selectedDate = ev?.date ?? widget.initialDate ?? DateTime.now();
    _selectedTime = _parseTime(ev?.time);
    _selectedCategory = ev?.category ?? ScheduleEvent.categories.first;

    if (ev?.childName != null && ev!.childName!.isNotEmpty) {
      _participants.addAll(
        ev.childName!
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty),
      );
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _participantCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  TimeOfDay? _parseTime(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final parts = raw.split(':');
    if (parts.length < 2) return null;
    return TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 0,
      minute: int.tryParse(parts[1]) ?? 0,
    );
  }

  String _formatTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime ?? TimeOfDay.now(),
    );
    if (picked != null) setState(() => _selectedTime = picked);
  }

  void _addParticipant() {
    final name = _participantCtrl.text.trim();
    if (name.isEmpty) return;
    if (_participants.any((p) => p.toLowerCase() == name.toLowerCase())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.participantAlreadyAdded(name),
          ),
        ),
      );
      return;
    }
    setState(() {
      _participants.add(name);
      _participantCtrl.clear();
    });
  }

  void _removeParticipant(int index) {
    setState(() => _participants.removeAt(index));
  }

  void _save() {
    setState(() => _submitted = true);

    if (!_validateAll()) return;

    final event = ScheduleEvent(
      id: widget.event?.id,
      title: _titleCtrl.text.trim(),
      description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      date: _selectedDate,
      time: _formatTime(_selectedTime!),
      childName: _participants.join(', '),
      category: _selectedCategory,
      createdAt: widget.event?.createdAt,
    );

    Navigator.of(context).pop(event);
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? l.editEvent : l.newEvent)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            children: [
              // ── Title ──────────────────────────────────────────────
              TextFormField(
                controller: _titleCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l.titleRequired,
                  prefixIcon: const Icon(Icons.title),
                  border: const OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return l.pleaseEnterEventTitle;
                  }
                  if (v.trim().length < 2) {
                    return l.titleMin2Event;
                  }
                  if (v.trim().length > 100) {
                    return l.titleMax100;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // ── Description ────────────────────────────────────────
              TextFormField(
                controller: _descCtrl,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: l.description,
                  prefixIcon: const Icon(Icons.notes),
                  border: const OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                validator: (v) {
                  if (v != null && v.trim().length > 500) {
                    return l.descriptionMax500;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // ── Date & Time ────────────────────────────────────────
              Text(
                l.dateTime,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _InfoTile(
                      icon: Icons.calendar_today,
                      label: DateFormat.yMMMd().format(_selectedDate),
                      onTap: _pickDate,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _InfoTile(
                      icon: Icons.access_time,
                      label:
                          _selectedTime != null
                              ? _selectedTime!.format(context)
                              : l.setTime,
                      onTap: _pickTime,
                      hasError: _timeError != null,
                    ),
                  ),
                ],
              ),
              if (_timeError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(
                    _timeError!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 24),

              // ── Category ───────────────────────────────────────────
              DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                decoration: InputDecoration(
                  labelText: l.category,
                  prefixIcon: const Icon(Icons.category),
                  border: const OutlineInputBorder(),
                ),
                items:
                    ScheduleEvent.categories
                        .map(
                          (c) => DropdownMenuItem(
                            value: c,
                            child: Text(c[0].toUpperCase() + c.substring(1)),
                          ),
                        )
                        .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _selectedCategory = v);
                },
              ),
              const SizedBox(height: 24),

              // ── Participants ────────────────────────────────────────
              Text(
                l.participants,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _participantCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        hintText: l.addAParticipant,
                        prefixIcon: const Icon(Icons.person_add_alt_1),
                        border: const OutlineInputBorder(),
                        enabledBorder:
                            _participantsError != null
                                ? OutlineInputBorder(
                                  borderSide: BorderSide(
                                    color: colorScheme.error,
                                  ),
                                )
                                : null,
                      ),
                      onSubmitted: (_) => _addParticipant(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _addParticipant,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              if (_participantsError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(
                    _participantsError!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: List.generate(_participants.length, (i) {
                  return Chip(
                    avatar: CircleAvatar(
                      child: Text(
                        _participants[i][0].toUpperCase(),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    label: Text(_participants[i]),
                    onDeleted: () => _removeParticipant(i),
                  );
                }),
              ),
              const SizedBox(height: 32),

              // ── Save button ────────────────────────────────────────
              FilledButton.icon(
                onPressed: _save,
                icon: Icon(_isEditing ? Icons.check : Icons.add),
                label: Text(_isEditing ? l.updateEvent : l.addEvent),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  textStyle: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// Private helper widget
// =============================================================================

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool hasError;

  const _InfoTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.hasError = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final borderColor = hasError ? colorScheme.error : Colors.transparent;

    return Material(
      color: colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: 1.5),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: hasError ? colorScheme.error : colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
      ),
    );
  }
}
