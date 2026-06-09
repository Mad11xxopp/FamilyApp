import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../l10n/app_localizations.dart';
import '../services/registration_profile_store.dart';
import '../widgets/service_scope.dart';
import 'doctor_registration_screen.dart';
import 'parent_onboarding_screen.dart';

/// Shown once after registration so the user can pick their family role.
/// The first user in the database is automatically assigned [familyAdmin].
class RoleSelectionScreen extends StatefulWidget {
  final String uid;
  final String? email;
  final VoidCallback onComplete;

  const RoleSelectionScreen({
    super.key,
    required this.uid,
    this.email,
    required this.onComplete,
  });

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  FamilyRole? _selected;
  bool _saving = false;
  bool _isFirst = false;
  bool _checking = true;
  bool _checked = false;
  RegistrationProfile? _profile;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_checked) return;
    _checked = true;
    _checkFirstUser();
  }

  Future<void> _checkFirstUser() async {
    final locator = ServiceScope.of(context);
    final first = await locator.roles.isFirstUser();
    final profile = await RegistrationProfileStore.load(widget.uid);
    if (mounted) {
      setState(() {
        _isFirst = first;
        _profile = profile;
        _checking = false;
      });
    }
  }

  Future<void> _confirm() async {
    final role = _isFirst ? FamilyRole.familyAdmin : _selected;
    if (role == null) return;

    setState(() => _saving = true);
    final locator = ServiceScope.of(context);
    final profile = _profile ?? await RegistrationProfileStore.load(widget.uid);
    final firebaseName = FirebaseAuth.instance.currentUser?.displayName?.trim();
    final fallbackName = widget.email?.split('@').first ?? 'User';
    final name =
        profile?.displayName.isNotEmpty == true
            ? profile!.displayName
            : firebaseName?.isNotEmpty == true
            ? firebaseName!
            : fallbackName;

    await locator.roles.registerMember(
      uid: widget.uid,
      name: name,
      role: role,
      firstName: profile?.firstName,
      lastName: profile?.lastName,
      birthYear: profile?.birthYear,
      phone: profile?.phone,
      email: widget.email,
    );
    await RegistrationProfileStore.clear(widget.uid);

    if (!mounted) return;
    if (role == FamilyRole.parent || role == FamilyRole.familyAdmin) {
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => ParentOnboardingScreen(uid: widget.uid),
        ),
      );
      if (!mounted) return;
    }
    widget.onComplete();
  }

  static const _roleIcons = <FamilyRole, IconData>{
    FamilyRole.parent: Icons.person,
    FamilyRole.caregiver: Icons.volunteer_activism,
    FamilyRole.child: Icons.child_care,
  };

  Map<FamilyRole, String> _roleDescriptions(AppLocalizations l) => {
    FamilyRole.parent: l.fullAccessAllFeatures,
    FamilyRole.caregiver: l.caregiverDescription,
    FamilyRole.child: l.childRoleDescription,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context)!;

    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l.chooseYourRole),
        backgroundColor: Colors.teal,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isFirst ? l.firstMemberMessage : l.selectYourRole,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              if (_isFirst) ...[
                _roleTile(
                  role: FamilyRole.familyAdmin,
                  icon: Icons.admin_panel_settings,
                  description: l.adminDescription,
                  selected: true,
                  scheme: scheme,
                ),
              ] else ...[
                for (final role in [
                  FamilyRole.parent,
                  FamilyRole.caregiver,
                  FamilyRole.child,
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _roleTile(
                      role: role,
                      icon: _roleIcons[role]!,
                      description: _roleDescriptions(l)[role]!,
                      selected: _selected == role,
                      scheme: scheme,
                      onTap: () => setState(() => _selected = role),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: _doctorVerificationTile(scheme),
                ),
              ],

              const Spacer(),

              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed:
                      (_isFirst || _selected != null) && !_saving
                          ? _confirm
                          : null,
                  child:
                      _saving
                          ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                          : Text(
                            l.continueButton,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _doctorVerificationTile(ColorScheme scheme) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap:
            _saving
                ? null
                : () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) => const DoctorRegistrationScreen(
                            useCurrentFirebaseUser: true,
                          ),
                    ),
                  );
                  if (!mounted) return;
                  if (ServiceScope.of(context).roles.currentRole ==
                      FamilyRole.doctor) {
                    widget.onComplete();
                  }
                },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: scheme.errorContainer,
                child: Icon(
                  Icons.medical_services_outlined,
                  color: scheme.onErrorContainer,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Doctor',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Separate verification required. Doctors only see approved child medical data.',
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.verified_user_outlined),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roleTile({
    required FamilyRole role,
    required IconData icon,
    required String description,
    required bool selected,
    required ColorScheme scheme,
    VoidCallback? onTap,
  }) {
    return Card(
      elevation: selected ? 4 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side:
            selected
                ? BorderSide(color: scheme.primary, width: 2)
                : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor:
                    selected ? scheme.primary : scheme.surfaceContainerHighest,
                child: Icon(
                  icon,
                  color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      roleLabels[role]!,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: selected ? scheme.primary : scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected) Icon(Icons.check_circle, color: scheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}
