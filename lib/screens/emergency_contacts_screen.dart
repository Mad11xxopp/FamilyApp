import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants.dart';
import '../models/child.dart';
import '../models/emergency_contact.dart';
import '../widgets/service_scope.dart';

class EmergencyContactsScreen extends StatefulWidget {
  const EmergencyContactsScreen({super.key});

  @override
  State<EmergencyContactsScreen> createState() =>
      _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState extends State<EmergencyContactsScreen> {
  bool _loading = true;
  String? _error;
  List<EmergencyContact> _contacts = [];
  List<Child> _children = [];

  bool get _canManage =>
      ServiceScope.of(context).roles.can(Permission.manageEmergencyContacts);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    try {
      final locator = ServiceScope.of(context);
      final familyId = locator.roles.currentMember?.familyId;
      final contacts = await locator.emergencyContactService.getContacts();
      final children = await locator.childRepo.getVisibleForFamily(familyId);

      if (!mounted) return;
      setState(() {
        _contacts = contacts;
        _children = children;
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

  Future<void> _openContactDialog({EmergencyContact? contact}) async {
    final result = await showDialog<EmergencyContact>(
      context: context,
      builder:
          (_) => _EmergencyContactDialog(contact: contact, children: _children),
    );
    if (result == null) return;
    if (!mounted) return;

    final service = ServiceScope.of(context).emergencyContactService;
    if (contact == null) {
      await service.addContact(result);
    } else {
      await service.updateContact(result.copyWith(id: contact.id));
    }
    await _load();
  }

  Future<void> _deleteContact(EmergencyContact contact) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            title: const Text('Delete contact?'),
            content: Text(contact.name),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
    );
    if (confirm != true) return;
    if (!mounted) return;
    await ServiceScope.of(
      context,
    ).emergencyContactService.deleteContact(contact);
    await _load();
  }

  Future<void> _copyPhone(String phone) async {
    await Clipboard.setData(ClipboardData(text: phone));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Phone copied')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Emergency contacts'),
        backgroundColor: Colors.teal,
      ),
      floatingActionButton:
          _canManage
              ? FloatingActionButton(
                onPressed: () => _openContactDialog(),
                child: const Icon(Icons.add),
              )
              : null,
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
                    const _ContactsBanner(),
                    const SizedBox(height: 12),
                    if (_contacts.isEmpty)
                      const _EmptyState()
                    else
                      ..._contacts.map(_contactCard),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
    );
  }

  Widget _contactCard(EmergencyContact contact) {
    final child = _childFor(contact.childId);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              contact.isPrimary
                  ? Colors.red.withValues(alpha: 0.12)
                  : Colors.teal.withValues(alpha: 0.12),
          child: Icon(
            contact.isPrimary ? Icons.emergency : Icons.contact_phone,
            color: contact.isPrimary ? Colors.red : Colors.teal,
          ),
        ),
        title: Text(
          contact.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          [
            contact.relation,
            if (child != null) child.name else 'family',
            if (contact.canPickup) 'authorized pickup',
            contact.phone,
          ].join(' • '),
        ),
        trailing: Wrap(
          spacing: 4,
          children: [
            IconButton(
              tooltip: 'Copy phone',
              icon: const Icon(Icons.copy),
              onPressed: () => _copyPhone(contact.phone),
            ),
            if (_canManage)
              PopupMenuButton<String>(
                onSelected: (value) {
                  switch (value) {
                    case 'edit':
                      _openContactDialog(contact: contact);
                    case 'delete':
                      _deleteContact(contact);
                  }
                },
                itemBuilder:
                    (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
              ),
          ],
        ),
      ),
    );
  }

  Child? _childFor(int? id) {
    if (id == null) return null;
    for (final child in _children) {
      if (child.id == id) return child;
    }
    return null;
  }
}

class _EmergencyContactDialog extends StatefulWidget {
  final EmergencyContact? contact;
  final List<Child> children;

  const _EmergencyContactDialog({this.contact, required this.children});

  @override
  State<_EmergencyContactDialog> createState() =>
      _EmergencyContactDialogState();
}

class _EmergencyContactDialogState extends State<_EmergencyContactDialog> {
  late final TextEditingController _name;
  late final TextEditingController _relation;
  late final TextEditingController _phone;
  late final TextEditingController _secondaryPhone;
  late final TextEditingController _notes;
  int? _childId;
  bool _canPickup = false;
  bool _isPrimary = false;

  @override
  void initState() {
    super.initState();
    final contact = widget.contact;
    _name = TextEditingController(text: contact?.name ?? '');
    _relation = TextEditingController(text: contact?.relation ?? '');
    _phone = TextEditingController(text: contact?.phone ?? '');
    _secondaryPhone = TextEditingController(
      text: contact?.secondaryPhone ?? '',
    );
    _notes = TextEditingController(text: contact?.notes ?? '');
    _childId = contact?.childId;
    _canPickup = contact?.canPickup ?? false;
    _isPrimary = contact?.isPrimary ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _relation.dispose();
    _phone.dispose();
    _secondaryPhone.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    if (_name.text.trim().isEmpty ||
        _relation.text.trim().isEmpty ||
        _phone.text.trim().isEmpty) {
      return;
    }

    Navigator.pop(
      context,
      EmergencyContact(
        id: widget.contact?.id,
        childId: _childId,
        name: _name.text.trim(),
        relation: _relation.text.trim(),
        phone: _phone.text.trim(),
        secondaryPhone: _emptyToNull(_secondaryPhone.text),
        notes: _emptyToNull(_notes.text),
        canPickup: _canPickup,
        isPrimary: _isPrimary,
        familyId: widget.contact?.familyId,
        createdAt: widget.contact?.createdAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.contact == null ? 'New contact' : 'Contact'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            TextField(
              controller: _relation,
              decoration: const InputDecoration(
                labelText: 'Relation',
                hintText: 'Parent, grandma, doctor, school',
              ),
            ),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone'),
            ),
            TextField(
              controller: _secondaryPhone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Second phone'),
            ),
            DropdownButtonFormField<int?>(
              initialValue: _childId,
              decoration: const InputDecoration(labelText: 'Child'),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Whole family'),
                ),
                ...widget.children.map(
                  (child) => DropdownMenuItem<int?>(
                    value: child.id,
                    child: Text(child.name),
                  ),
                ),
              ],
              onChanged: (value) => setState(() => _childId = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _isPrimary,
              title: const Text('Primary emergency contact'),
              onChanged: (value) => setState(() => _isPrimary = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _canPickup,
              title: const Text('Can pick up children'),
              onChanged: (value) => setState(() => _canPickup = value),
            ),
            TextField(
              controller: _notes,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }

  String? _emptyToNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

class _ContactsBanner extends StatelessWidget {
  const _ContactsBanner();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.teal.shade700,
      child: const Padding(
        padding: EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.verified_user, color: Colors.white),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Offline list of emergency contacts and people authorized to pick up children.',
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

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No emergency contacts yet.')),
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
            const Text('Could not load emergency contacts'),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
