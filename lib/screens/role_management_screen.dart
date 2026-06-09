import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../l10n/app_localizations.dart';
import '../models/family_member.dart';
import '../widgets/service_scope.dart';
import 'doctor_access_management_screen.dart';

/// Admin-only screen for viewing all family members and changing their roles.
class RoleManagementScreen extends StatefulWidget {
  const RoleManagementScreen({super.key});

  @override
  State<RoleManagementScreen> createState() => _RoleManagementScreenState();
}

class _RoleManagementScreenState extends State<RoleManagementScreen> {
  List<FamilyMember> _members = [];
  bool _loading = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    final locator = ServiceScope.of(context);
    final members = await locator.roles.getAllMembers();
    if (mounted) {
      setState(() {
        _members = members;
        _loading = false;
      });
    }
  }

  Future<void> _changeRole(FamilyMember member) async {
    final locator = ServiceScope.of(context);
    final currentUid = locator.roles.currentMember?.uid;

    // Don't allow admin to demote themselves.
    if (member.uid == currentUid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.cannotChangeOwnRole),
        ),
      );
      return;
    }

    final assignableRoles =
        FamilyRole.values.where((role) => role != FamilyRole.doctor).toList();
    final picked = await showDialog<FamilyRole>(
      context: context,
      builder:
          (ctx) => SimpleDialog(
            title: Text(
              AppLocalizations.of(context)!.changeRoleFor(member.name),
            ),
            children:
                assignableRoles.map((role) {
                  return SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, role),
                    child: ListTile(
                      leading: Icon(
                        role == member.role
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: role == member.role ? Colors.teal : null,
                      ),
                      title: Text(roleLabels[role]!),
                      dense: true,
                    ),
                  );
                }).toList(),
          ),
    );

    if (picked == null || picked == member.role) return;
    if (member.id == null) return;

    await locator.roles.updateMemberRole(member.id!, picked);
    _load();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(
            context,
          )!.memberRoleChanged(member.name, roleLabels[picked]!),
        ),
      ),
    );
  }

  static const _roleIcons = <FamilyRole, IconData>{
    FamilyRole.familyAdmin: Icons.admin_panel_settings,
    FamilyRole.parent: Icons.person,
    FamilyRole.caregiver: Icons.volunteer_activism,
    FamilyRole.child: Icons.child_care,
    FamilyRole.doctor: Icons.medical_services_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.manageRoles),
        backgroundColor: Colors.teal,
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _members.isEmpty
              ? Center(
                child: Text(AppLocalizations.of(context)!.noFamilyMembers),
              )
              : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _members.length + 1,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  if (i == _members.length) {
                    return _DoctorRoleInfoCard(scheme: scheme);
                  }
                  final m = _members[i];
                  return Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: scheme.primaryContainer,
                        child: Icon(
                          _roleIcons[m.role] ?? Icons.person,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      title: Text(
                        m.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${roleLabels[m.role]} • ${m.email ?? "no email"}',
                      ),
                      trailing:
                          m.role == FamilyRole.doctor
                              ? const Icon(Icons.verified_user_outlined)
                              : IconButton(
                                icon: const Icon(Icons.edit),
                                tooltip:
                                    AppLocalizations.of(context)!.changeRole,
                                onPressed: () => _changeRole(m),
                              ),
                    ),
                  );
                },
              ),
    );
  }
}

class _DoctorRoleInfoCard extends StatelessWidget {
  final ColorScheme scheme;

  const _DoctorRoleInfoCard({required this.scheme});

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: scheme.errorContainer,
              child: Icon(
                Icons.medical_services_outlined,
                color: scheme.onErrorContainer,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Doctor', style: TextStyle(fontWeight: FontWeight.w700)),
                  SizedBox(height: 3),
                  Text(
                    'Verified external role. Manage child medical access separately.',
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const DoctorAccessManagementScreen(),
                  ),
                );
              },
              child: const Text('Access'),
            ),
          ],
        ),
      ),
    );
  }
}
