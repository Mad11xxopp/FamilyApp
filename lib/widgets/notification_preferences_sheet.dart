import 'package:flutter/material.dart';

import '../models/notification_preferences.dart';
import '../models/notification_reminder.dart';
import '../services/notification_manager.dart';
import 'service_scope.dart';

Future<void> showNotificationPreferencesSheet(
  BuildContext context, {
  NotificationManager? manager,
}) async {
  final notificationManager =
      manager ?? ServiceScope.of(context).notificationManager;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _NotificationPreferencesSheet(manager: notificationManager),
  );
}

class _NotificationPreferencesSheet extends StatelessWidget {
  final NotificationManager manager;

  const _NotificationPreferencesSheet({required this.manager});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: manager,
        builder: (context, _) {
          final prefs = manager.preferences;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              20 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                Text(
                  'Notification preferences',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: prefs.soundEnabled,
                  title: const Text('Sound'),
                  secondary: const Icon(Icons.volume_up_outlined),
                  onChanged:
                      (value) => manager.updatePreferences(
                        prefs.copyWith(soundEnabled: value),
                      ),
                ),
                DropdownButtonFormField<int>(
                  initialValue: prefs.defaultLeadMinutes,
                  decoration: const InputDecoration(
                    labelText: 'Default reminder timing',
                    prefixIcon: Icon(Icons.schedule),
                  ),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('At time')),
                    DropdownMenuItem(
                      value: 10,
                      child: Text('10 minutes before'),
                    ),
                    DropdownMenuItem(
                      value: 30,
                      child: Text('30 minutes before'),
                    ),
                    DropdownMenuItem(value: 60, child: Text('1 hour before')),
                    DropdownMenuItem(value: 1440, child: Text('1 day before')),
                  ],
                  onChanged:
                      (value) => manager.updatePreferences(
                        prefs.copyWith(defaultLeadMinutes: value),
                      ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<RepeatRule>(
                  initialValue: prefs.defaultRepeatRule,
                  decoration: const InputDecoration(
                    labelText: 'Default repeat',
                    prefixIcon: Icon(Icons.repeat),
                  ),
                  items:
                      RepeatRule.values
                          .map(
                            (rule) => DropdownMenuItem(
                              value: rule,
                              child: Text(_repeatLabel(rule)),
                            ),
                          )
                          .toList(),
                  onChanged:
                      (value) => manager.updatePreferences(
                        prefs.copyWith(defaultRepeatRule: value),
                      ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Categories',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                ...ReminderType.values.map(
                  (type) => SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: prefs.enabledFor(type),
                    title: Text(_categoryLabel(type)),
                    secondary: Icon(_categoryIcon(type)),
                    onChanged:
                        (enabled) =>
                            _setCategory(manager, prefs, type, enabled),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _setCategory(
    NotificationManager manager,
    NotificationPreferences prefs,
    ReminderType type,
    bool enabled,
  ) {
    final categories = {...prefs.enabledCategories};
    if (enabled) {
      categories.add(type);
    } else {
      categories.remove(type);
    }
    manager.updatePreferences(prefs.copyWith(enabledCategories: categories));
  }

  String _categoryLabel(ReminderType type) {
    switch (type) {
      case ReminderType.event:
        return 'Schedule and events';
      case ReminderType.medication:
        return 'Health and medication';
      case ReminderType.chore:
        return 'Chores';
      case ReminderType.shopping:
        return 'Shopping';
      case ReminderType.document:
        return 'Documents';
      case ReminderType.allowance:
        return 'Allowance';
      case ReminderType.general:
        return 'General';
    }
  }

  IconData _categoryIcon(ReminderType type) {
    switch (type) {
      case ReminderType.event:
        return Icons.event_outlined;
      case ReminderType.medication:
        return Icons.medication_outlined;
      case ReminderType.chore:
        return Icons.checklist;
      case ReminderType.shopping:
        return Icons.shopping_cart_outlined;
      case ReminderType.document:
        return Icons.folder_shared_outlined;
      case ReminderType.allowance:
        return Icons.savings_outlined;
      case ReminderType.general:
        return Icons.notifications_outlined;
    }
  }

  String _repeatLabel(RepeatRule rule) {
    switch (rule) {
      case RepeatRule.none:
        return 'No repeat';
      case RepeatRule.daily:
        return 'Daily';
      case RepeatRule.weekly:
        return 'Weekly';
      case RepeatRule.monthly:
        return 'Monthly';
    }
  }
}
