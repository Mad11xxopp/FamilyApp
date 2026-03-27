import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../core/constants.dart';
import '../l10n/app_localizations.dart';
import '../widgets/service_scope.dart';
import '../settings_notifier.dart';
import 'profile_screen.dart';
import 'mode_screen.dart';
import 'language_screen.dart';
import 'pin_screen.dart';
import 'role_management_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final locator = ServiceScope.of(context);
    final role = locator.roles.currentRole;

    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.settings), backgroundColor: Colors.teal),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          // Profile header
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 40,
                  child: Text(
                    user?.email?[0].toUpperCase() ?? '?',
                    style: const TextStyle(fontSize: 32),
                  ),
                ),
                const SizedBox(height: 12),
                Text(user?.email ?? '', style: const TextStyle(fontSize: 16)),
                if (role != null) ...[
                  const SizedBox(height: 4),
                  Chip(label: Text(roleLabels[role] ?? role.name, style: const TextStyle(fontSize: 12))),
                ],
              ],
            ),
          ),

          const SizedBox(height: 24),
          const Divider(),

          // Navigation tiles
          ListTile(
            leading: const Icon(Icons.person, color: Colors.teal),
            title: Text(l.profile),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.dark_mode, color: Colors.teal),
            title: Text(l.appearance),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ModeScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.language, color: Colors.teal),
            title: Text(l.language),
            subtitle: ValueListenableBuilder<Locale>(
              valueListenable: localeNotifier,
              builder: (_, locale, __) {
                final labels = {'en': l.english, 'ru': l.russian, 'kk': l.kazakh};
                return Text(labels[locale.languageCode] ?? locale.languageCode);
              },
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LanguageScreen())),
          ),
          if (locator.roles.can(Permission.managePIN))
            ListTile(
              leading: const Icon(Icons.lock, color: Colors.teal),
              title: Text(l.pinLock),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PinScreen())),
            ),
          if (locator.roles.can(Permission.manageRoles))
            ListTile(
              leading: const Icon(Icons.admin_panel_settings, color: Colors.teal),
              title: Text(l.manageRoles),
              subtitle: Text(l.assignFamilyMemberRoles),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RoleManagementScreen())),
            ),

          const Divider(),

          // Logout
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: Text(l.logout, style: const TextStyle(color: Colors.red)),
            onTap: () async {
              locator.roles.clear();
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
      ),
    );
  }
}
