import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/constants.dart';
import '../models/family.dart';
import '../models/family_member.dart';
import '../widgets/service_scope.dart';

/// Dashboard showing family info, members, and the invite code.
class FamilyDashboardScreen extends StatefulWidget {
  const FamilyDashboardScreen({super.key});

  @override
  State<FamilyDashboardScreen> createState() => _FamilyDashboardScreenState();
}

class _FamilyDashboardScreenState extends State<FamilyDashboardScreen> {
  Family? _family;
  List<FamilyMember> _members = [];
  bool _loading = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    final locator = ServiceScope.of(context);
    final member = locator.roles.currentMember;
    if (member == null || member.familyId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    final family = await locator.familyService.getFamilyById(member.familyId!);
    final members = await locator.familyService.getFamilyMembers(
      member.familyId!,
    );

    if (mounted) {
      setState(() {
        _family = family;
        _members = members;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_family == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('My Family'),
          backgroundColor: Colors.teal,
        ),
        body: const Center(child: Text('You are not part of a family yet.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(_family!.name), backgroundColor: Colors.teal),
      body: RefreshIndicator(
        onRefresh: () async {
          await _load();
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Family code card
            Card(
              color: scheme.primaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text(
                      'Family Invite Code',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _family!.familyCode,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 6,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 12),
                        IconButton(
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: _family!.familyCode),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Code copied')),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Share this code to invite new members',
                      style: TextStyle(
                        color: scheme.onPrimaryContainer.withAlpha(180),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Members heading
            Text(
              'Family Members (${_members.length})',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            // Member list
            ..._members.map(
              (m) => Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _roleColor(m.role),
                    child: Icon(
                      _roleIcon(m.role),
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    m.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(roleLabels[m.role] ?? m.role.name),
                  trailing:
                      m.uid == _family!.createdBy
                          ? Chip(
                            label: const Text(
                              'Admin',
                              style: TextStyle(fontSize: 11),
                            ),
                            backgroundColor: Colors.amber[100],
                          )
                          : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _roleColor(FamilyRole role) {
    switch (role) {
      case FamilyRole.familyAdmin:
        return Colors.deepPurple;
      case FamilyRole.parent:
        return Colors.teal;
      case FamilyRole.caregiver:
        return Colors.orange;
      case FamilyRole.child:
        return Colors.blue;
      case FamilyRole.doctor:
        return Colors.red;
    }
  }

  IconData _roleIcon(FamilyRole role) {
    switch (role) {
      case FamilyRole.familyAdmin:
        return Icons.admin_panel_settings;
      case FamilyRole.parent:
        return Icons.person;
      case FamilyRole.caregiver:
        return Icons.volunteer_activism;
      case FamilyRole.child:
        return Icons.child_care;
      case FamilyRole.doctor:
        return Icons.medical_services_outlined;
    }
  }
}
