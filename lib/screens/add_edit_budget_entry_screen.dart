import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../models/budget_entry.dart';
import '../services/budget_service.dart';

/// A full-screen form for creating or editing a [BudgetEntry].
///
/// Pass an existing [entry] to open in **edit** mode; omit it for **add** mode.
/// On save the screen pops with the resulting [BudgetEntry] via
/// `Navigator.pop(context, budgetEntry)`.
class AddEditBudgetEntryScreen extends StatefulWidget {
  final BudgetEntry? entry;

  const AddEditBudgetEntryScreen({super.key, this.entry});

  @override
  State<AddEditBudgetEntryScreen> createState() =>
      _AddEditBudgetEntryScreenState();
}

class _AddEditBudgetEntryScreenState extends State<AddEditBudgetEntryScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _notesCtrl;
  late String _selectedCategory;
  late DateTime _selectedDate;
  String? _dateError;

  /// Switches to [AutovalidateMode.onUserInteraction] after the first submit.
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  bool get _isEditing => widget.entry != null;

  static const int _titleMaxLength = 80;
  static const double _amountMax = 99999999;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _amountCtrl = TextEditingController(
      text: e != null ? e.allocatedAmount.toStringAsFixed(0) : '',
    );
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _selectedCategory = e?.category ?? BudgetService.defaultCategories.first;
    _selectedDate = e?.date ?? DateTime.now();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Validation helpers
  // ---------------------------------------------------------------------------

  String? _validateTitle(String? value) {
    final l = AppLocalizations.of(context)!;
    if (value == null || value.trim().isEmpty) {
      return l.pleaseEnterTitle;
    }
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      return l.titleMin2;
    }
    if (trimmed.length > _titleMaxLength) {
      return l.titleMaxLength(_titleMaxLength);
    }
    return null;
  }

  String? _validateAmount(String? value) {
    final l = AppLocalizations.of(context)!;
    if (value == null || value.trim().isEmpty) {
      return l.pleaseEnterAmount;
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null) {
      return l.enterValidNumber;
    }
    if (parsed <= 0) {
      return l.amountGreaterZero;
    }
    if (parsed > _amountMax) {
      return l.amountMaxLimit(_amountMax.toStringAsFixed(0));
    }
    return null;
  }

  String? _validateCategory(String? value) {
    if (value == null || value.isEmpty) {
      return AppLocalizations.of(context)!.pleaseSelectCategory;
    }
    return null;
  }

  bool _validateDate() {
    final l = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final earliest = DateTime(2020);
    final latest = DateTime(now.year + 2, 12, 31);

    if (_selectedDate.isBefore(earliest)) {
      setState(() => _dateError = l.dateNotBefore2020);
      return false;
    }
    if (_selectedDate.isAfter(latest)) {
      setState(() => _dateError = l.dateTooFarFuture);
      return false;
    }
    setState(() => _dateError = null);
    return true;
  }

  // ---------------------------------------------------------------------------
  // Save
  // ---------------------------------------------------------------------------

  void _save() {
    // Turn on live validation after the first submit attempt.
    setState(() => _autovalidateMode = AutovalidateMode.onUserInteraction);

    final formValid = _formKey.currentState!.validate();
    final dateValid = _validateDate();
    if (!formValid || !dateValid) return;

    final result = BudgetEntry(
      id: widget.entry?.id,
      title: _titleCtrl.text.trim(),
      category: _selectedCategory,
      allocatedAmount: double.parse(_amountCtrl.text.trim()),
      date: _selectedDate,
      notes: _notesCtrl.text.trim(),
      createdAt: widget.entry?.createdAt,
    );

    Navigator.pop(context, result);
  }

  // ---------------------------------------------------------------------------
  // Discard confirmation
  // ---------------------------------------------------------------------------

  bool get _hasUnsavedChanges {
    final e = widget.entry;
    if (e == null) {
      return _titleCtrl.text.trim().isNotEmpty ||
          _amountCtrl.text.trim().isNotEmpty ||
          _notesCtrl.text.trim().isNotEmpty;
    }
    return _titleCtrl.text.trim() != e.title ||
        _amountCtrl.text.trim() != e.allocatedAmount.toStringAsFixed(0) ||
        _selectedCategory != e.category ||
        _selectedDate != e.date ||
        _notesCtrl.text.trim() != e.notes;
  }

  Future<bool> _onWillPop() async {
    if (!_hasUnsavedChanges) return true;
    final l = AppLocalizations.of(context)!;
    final discard = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: Text(l.discardChanges),
            content: Text(l.unsavedChangesConfirm),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l.keepEditing),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l.discard),
              ),
            ],
          ),
    );
    return discard ?? false;
  }

  // ---------------------------------------------------------------------------
  // Date picker
  // ---------------------------------------------------------------------------

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final dateStr =
        '${_selectedDate.year}-'
        '${_selectedDate.month.toString().padLeft(2, '0')}-'
        '${_selectedDate.day.toString().padLeft(2, '0')}';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _onWillPop()) {
          if (context.mounted) Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _isEditing
                ? AppLocalizations.of(context)!.editBudgetEntry
                : AppLocalizations.of(context)!.addBudgetEntry,
          ),
          backgroundColor: Colors.teal,
          actions: [
            IconButton(
              icon: const Icon(Icons.check),
              tooltip: AppLocalizations.of(context)!.save,
              onPressed: _save,
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            autovalidateMode: _autovalidateMode,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Title ──────────────────────────────────────────
                TextFormField(
                  controller: _titleCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: _titleMaxLength,
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(context)!.titleRequired,
                    hintText: AppLocalizations.of(context)!.titleHint,
                    prefixIcon: const Icon(Icons.title),
                    border: const OutlineInputBorder(),
                  ),
                  validator: _validateTitle,
                ),
                const SizedBox(height: 16),

                // ── Amount ─────────────────────────────────────────
                TextFormField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(context)!.amountLabel,
                    hintText: AppLocalizations.of(context)!.amountHint,
                    prefixIcon: const Icon(Icons.attach_money),
                    border: const OutlineInputBorder(),
                  ),
                  validator: _validateAmount,
                ),
                const SizedBox(height: 16),

                // ── Category ───────────────────────────────────────
                DropdownButtonFormField<String>(
                  initialValue: _selectedCategory,
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(context)!.categoryRequired,
                    prefixIcon: const Icon(Icons.category),
                    border: const OutlineInputBorder(),
                  ),
                  items:
                      BudgetService.defaultCategories
                          .map(
                            (c) => DropdownMenuItem(value: c, child: Text(c)),
                          )
                          .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedCategory = val);
                  },
                  validator: _validateCategory,
                ),
                const SizedBox(height: 16),

                // ── Date ───────────────────────────────────────────
                InkWell(
                  onTap: _pickDate,
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: AppLocalizations.of(context)!.dateRequired,
                      prefixIcon: const Icon(Icons.calendar_today),
                      border: const OutlineInputBorder(),
                      suffixIcon: const Icon(Icons.arrow_drop_down),
                      errorText: _dateError,
                    ),
                    child: Text(dateStr),
                  ),
                ),
                const SizedBox(height: 16),

                // ── Notes ──────────────────────────────────────────
                TextFormField(
                  controller: _notesCtrl,
                  maxLines: 3,
                  maxLength: 200,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(context)!.notesOptional,
                    hintText: AppLocalizations.of(context)!.notesHint,
                    prefixIcon: const Icon(Icons.notes),
                    border: const OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 24),

                // ── Save button ────────────────────────────────────
                ElevatedButton.icon(
                  onPressed: _save,
                  icon: Icon(_isEditing ? Icons.save : Icons.add),
                  label: Text(
                    _isEditing
                        ? AppLocalizations.of(context)!.saveChanges
                        : AppLocalizations.of(context)!.addEntry,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
