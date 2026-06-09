import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../core/constants.dart';
import '../l10n/app_localizations.dart';
import '../widgets/notification_bell_button.dart';
import '../widgets/notification_center_sheet.dart';
import '../widgets/notification_preferences_sheet.dart';
import '../widgets/service_scope.dart';
import '../settings_notifier.dart';
import 'profile_screen.dart';
import 'mode_screen.dart';
import 'language_screen.dart';
import 'pin_screen.dart';
import 'role_management_screen.dart';
import 'audit_log_screen.dart';
import 'documents_screen.dart';
import 'emergency_contacts_screen.dart';
import 'family_dashboard_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final locator = ServiceScope.of(context);
    final role = locator.roles.currentRole;

    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.settings),
        backgroundColor: Colors.teal,
        actions: const [NotificationBellButton()],
      ),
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
                  Chip(
                    label: Text(
                      roleLabels[role] ?? role.name,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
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
            onTap:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                ),
          ),
          if (locator.roles.can(Permission.manageFamily))
            ListTile(
              leading: const Icon(Icons.family_restroom, color: Colors.teal),
              title: const Text('Family management'),
              subtitle: const Text('Members, roles and family setup'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const FamilyDashboardScreen(),
                    ),
                  ),
            ),
          ListTile(
            leading: const Icon(Icons.dark_mode, color: Colors.teal),
            title: Text(l.appearance),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ModeScreen()),
                ),
          ),
          ListTile(
            leading: const Icon(Icons.language, color: Colors.teal),
            title: Text(l.language),
            subtitle: ValueListenableBuilder<Locale>(
              valueListenable: localeNotifier,
              builder: (_, locale, __) {
                final labels = {
                  'en': l.english,
                  'ru': l.russian,
                  'kk': l.kazakh,
                };
                return Text(labels[locale.languageCode] ?? locale.languageCode);
              },
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap:
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LanguageScreen()),
                ),
          ),
          if (locator.roles.can(Permission.managePIN))
            ListTile(
              leading: const Icon(Icons.lock, color: Colors.teal),
              title: Text(l.pinLock),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PinScreen()),
                  ),
            ),
          if (locator.roles.can(Permission.viewEmergencyContacts))
            ListTile(
              leading: const Icon(Icons.contact_phone, color: Colors.teal),
              title: const Text('Emergency contacts'),
              subtitle: const Text('Pickup authorization and emergency calls'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const EmergencyContactsScreen(),
                    ),
                  ),
            ),
          if (locator.roles.can(Permission.viewDocuments))
            ListTile(
              leading: const Icon(Icons.folder_shared, color: Colors.teal),
              title: const Text('Документы'),
              subtitle: const Text('PIN-защита, PDF и фото для поездок'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const DocumentsScreen()),
                  ),
            ),
          if (locator.roles.can(Permission.viewNotifications))
            ListTile(
              leading: const Icon(
                Icons.notifications_active,
                color: Colors.teal,
              ),
              title: const Text('Notification center'),
              subtitle: const Text(
                'Events, health, chores, shopping, allowance',
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => showNotificationCenter(context),
            ),
          if (locator.roles.can(Permission.manageNotifications))
            ListTile(
              leading: const Icon(Icons.tune, color: Colors.teal),
              title: const Text('Notification preferences'),
              subtitle: const Text(
                'Categories, sound, timing and repeat rules',
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => showNotificationPreferencesSheet(context),
            ),
          if (locator.roles.can(Permission.manageRoles))
            ListTile(
              leading: const Icon(
                Icons.admin_panel_settings,
                color: Colors.teal,
              ),
              title: Text(l.manageRoles),
              subtitle: Text(l.assignFamilyMemberRoles),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const RoleManagementScreen(),
                    ),
                  ),
            ),
          if (locator.roles.can(Permission.viewAuditLog))
            ListTile(
              leading: const Icon(Icons.history, color: Colors.teal),
              title: const Text('Журнал действий'),
              subtitle: const Text('Локальные изменения родителей'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AuditLogScreen()),
                  ),
            ),

          const Divider(),

          // Logout
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: Text(l.logout, style: const TextStyle(color: Colors.red)),
            onTap: () async {
              await locator.pushNotificationService.stop();
              locator.notificationManager.stop();
              locator.roles.clear();
              locator.apiClient.clearToken();
              await FirebaseAuth.instance.signOut();
              if (!context.mounted) return;
              Navigator.of(
                context,
                rootNavigator: true,
              ).popUntil((route) => route.isFirst);
            },
          ),
        ],
      ),
    );
  }
}
