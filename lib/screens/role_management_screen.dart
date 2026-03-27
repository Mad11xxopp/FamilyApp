import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../l10n/app_localizations.dart';
import '../models/family_member.dart';
import '../widgets/service_scope.dart';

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
    if (mounted) setState(() { _members = members; _loading = false; });
  }

  Future<void> _changeRole(FamilyMember member) async {
    final locator = ServiceScope.of(context);
    final currentUid = locator.roles.currentMember?.uid;

    // Don't allow admin to demote themselves.
    if (member.uid == currentUid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.cannotChangeOwnRole)),
      );
      return;
    }

    final picked = await showDialog<FamilyRole>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(AppLocalizations.of(context)!.changeRoleFor(member.name)),
        children: FamilyRole.values.map((role) {
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, role),
            child: ListTile(
              leading: Icon(
                role == member.role ? Icons.radio_button_checked : Icons.radio_button_off,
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
      SnackBar(content: Text(AppLocalizations.of(context)!.memberRoleChanged(member.name, roleLabels[picked]!))),
    );
  }

  static const _roleIcons = <FamilyRole, IconData>{
    FamilyRole.familyAdmin: Icons.admin_panel_settings,
    FamilyRole.parent: Icons.person,
    FamilyRole.caregiver: Icons.volunteer_activism,
    FamilyRole.child: Icons.child_care,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.manageRoles),
        backgroundColor: Colors.teal,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _members.isEmpty
              ? Center(child: Text(AppLocalizations.of(context)!.noFamilyMembers))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _members.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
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
                        title: Text(m.name,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          '${roleLabels[m.role]} • ${m.email ?? "no email"}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.edit),
                          tooltip: AppLocalizations.of(context)!.changeRole,
                          onPressed: () => _changeRole(m),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
